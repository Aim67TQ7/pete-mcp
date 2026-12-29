output "service_url" {
  description = "Address of the gateway. Set as the SERVICE_URL repository variable."
  value       = local.public_url
}

output "deploy_role_arn" {
  description = "Role assumed by GitHub Actions. Set as the AWS_ROLE_ARN repository variable."
  value       = aws_iam_role.deploy.arn
}

output "ecr_repository_url" {
  description = "Image repository. Set as the ECR_REPOSITORY repository variable."
  value       = aws_ecr_repository.gateway.repository_url
}

output "ecs_cluster" {
  description = "ECS cluster name. Set as the ECS_CLUSTER repository variable."
  value       = aws_ecs_cluster.main.name
}

output "secret_parameters" {
  description = "SSM parameters whose values must be set before the first deploy."
  value       = [for p in aws_ssm_parameter.secret : p.name]
}
