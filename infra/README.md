# Infrastructure and deployment

Terraform for running the gateway on AWS, and the pipeline that releases to it.

> Status: the Terraform is validated in CI on every push. It has not been applied to a live AWS account from this repository, so treat the first apply as untested and read the plan before approving it.

## What gets built

```
            Internet
               |
     Application Load Balancer        HTTP -> HTTPS redirect when a certificate is set
               |  /healthz checks
        +------+------+
        |             |
   gateway task   gateway task        ECS Fargate, 1 to 4 tasks, scales on CPU
        |
   worker task                        ECS Fargate, 1 task, no inbound traffic
        |
   PostgreSQL and connector APIs      outside AWS, reached over TLS
```

| File | Contents |
| --- | --- |
| `terraform/network.tf` | VPC, two public subnets, security groups |
| `terraform/alb.tf` | Load balancer, target group, listeners |
| `terraform/ecr.tf` | Image repository with scan on push and immutable tags |
| `terraform/ecs.tf` | Cluster, task definitions, services, autoscaling |
| `terraform/iam.tf` | Task roles and the GitHub Actions deploy role |
| `terraform/secrets.tf` | SSM parameters for secrets |
| `terraform/observability.tf` | Alarms and the notification topic |
| `scripts/release.sh` | Registers a task definition with a new image and updates a service |
| `scripts/smoke-test.sh` | Checks the live endpoint after a release |

## Design decisions

**No stored cloud credentials.** GitHub Actions assumes a role through OIDC. The role's trust policy accepts only the `main` branch of this repository, and its permissions cover pushing one image repository and updating two services.

**Containers run locked down.** Read-only root filesystem, all Linux capabilities dropped, and a task role with no AWS permissions. Only the load balancer's security group can reach the gateway port.

**Secrets stay out of state and out of the repository.** Terraform creates each SSM parameter with a placeholder and then ignores its value. ECS injects the real values at start; the application never calls AWS.

**Two layers of rollback.** ECS stops and reverts a release whose tasks never become healthy (deployment circuit breaker). The pipeline then checks the public endpoint itself, and if that fails it restores the task definitions it recorded before the release.

**Releases are immutable and traceable.** Each image is tagged with its commit SHA, tags cannot be overwritten, and the last 20 images are kept so any recent release can be restored.

**Terraform owns the shape, the pipeline owns the release.** Services ignore changes to their task definition and task count, so an infrastructure change never rolls back a release and autoscaling is never fought.

**Public subnets, on purpose.** Tasks have public addresses for outbound calls, which avoids NAT gateway cost. The trade-off is that isolation rests on security groups alone. Move the tasks to private subnets with NAT or VPC endpoints for a stricter posture.

## First deployment

Requires Terraform 1.10 or newer, the AWS CLI, Docker, and an AWS account you can administer.

1. Create a state bucket once, with versioning on:

   ```sh
   aws s3api create-bucket --bucket YOUR-STATE-BUCKET --region us-east-1
   aws s3api put-bucket-versioning --bucket YOUR-STATE-BUCKET --versioning-configuration Status=Enabled
   ```

2. Initialise and create the image repository first, because the services need an image to start:

   ```sh
   cd infra/terraform
   cp terraform.tfvars.example terraform.tfvars
   terraform init -backend-config="bucket=YOUR-STATE-BUCKET" -backend-config="key=pete-mcp/terraform.tfstate" -backend-config="region=us-east-1" -backend-config="use_lockfile=true"
   terraform apply -target=aws_ecr_repository.gateway
   ```

3. Push a first image under the `bootstrap` tag:

   ```sh
   REPO=$(terraform output -raw ecr_repository_url)
   aws ecr get-login-password | docker login --username AWS --password-stdin "${REPO%/*}"
   docker build --platform linux/amd64 -t "$REPO:bootstrap" ../..
   docker push "$REPO:bootstrap"
   ```

4. Apply the rest, then set each secret listed in the `secret_parameters` output:

   ```sh
   terraform apply
   aws ssm put-parameter --overwrite --type SecureString --name /pete-mcp/production/DATABASE_URL --value 'postgresql://...'
   aws ecs update-service --cluster pete-mcp --service gateway --force-new-deployment
   aws ecs update-service --cluster pete-mcp --service worker --force-new-deployment
   ```

5. Copy the outputs into the repository's Actions variables (Settings, Secrets and variables, Actions, Variables):

   | Variable | Terraform output |
   | --- | --- |
   | `AWS_ROLE_ARN` | `deploy_role_arn` |
   | `ECR_REPOSITORY` | `ecr_repository_url` |
   | `ECS_CLUSTER` | `ecs_cluster` |
   | `SERVICE_URL` | `service_url` |
   | `AWS_REGION` | the region you deployed to |

Until `AWS_ROLE_ARN` is set, the deploy workflow skips every job.

## Releasing

Every push to `main` that touches the application runs the `deploy` workflow:

1. Run the tests.
2. Build the image and push it to ECR, tagged with the commit SHA.
3. Record the task definitions currently running.
4. Register new task definitions with the new image and update both services.
5. Wait for the services to become stable.
6. Check `/healthz` on the public address, and confirm an unauthenticated call is still refused.
7. If any step from 4 onward fails, restore the recorded task definitions and fail the run.

The `production` environment in the workflow can be given required reviewers in the repository settings to add a manual approval before step 3.

## Operating it

| Task | Command |
| --- | --- |
| Tail gateway logs | `aws logs tail /ecs/pete-mcp/gateway --follow` |
| Tail worker logs | `aws logs tail /ecs/pete-mcp/worker --follow` |
| See what is deployed | `aws ecs describe-services --cluster pete-mcp --services gateway worker --query 'services[].{name:serviceName,task:taskDefinition,running:runningCount}'` |
| Roll back by hand | `aws ecs update-service --cluster pete-mcp --service gateway --task-definition pete-mcp-gateway:REVISION` |
| Rotate a secret | `aws ssm put-parameter --overwrite ...` then `aws ecs update-service ... --force-new-deployment` |

Alarms cover three conditions: no healthy gateway task behind the load balancer, a burst of 5xx responses, and no running worker. Set `alarm_email` to receive them.

## Cost

A rough monthly estimate in `us-east-1` at the default size, before data transfer: the load balancer is the largest fixed cost at around $20, and two quarter-vCPU Fargate tasks add around $18. Logs, alarms and Container Insights add a few dollars. Check the AWS pricing pages before relying on these numbers.

Remove everything with `terraform destroy`. The state bucket is not managed here and has to be deleted separately.
