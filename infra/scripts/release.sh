#!/usr/bin/env bash
# Registers a new revision of a service's task definition that differs from the
# running one only in its image, then points the service at it.
#
#   release.sh CLUSTER SERVICE IMAGE
set -euo pipefail

cluster="$1" service="$2" image="$3"

current=$(aws ecs describe-services --cluster "$cluster" --services "$service" \
  --query 'services[0].taskDefinition' --output text)

# Copy the running definition, swap the image, and drop the read-only fields
# that RegisterTaskDefinition rejects.
aws ecs describe-task-definition --task-definition "$current" --query taskDefinition \
  | jq --arg image "$image" '
      .containerDefinitions[0].image = $image
      | del(.taskDefinitionArn, .revision, .status, .requiresAttributes,
            .compatibilities, .registeredAt, .registeredBy)' \
  > "$RUNNER_TEMP/taskdef-$service.json"

new=$(aws ecs register-task-definition \
  --cli-input-json "file://$RUNNER_TEMP/taskdef-$service.json" \
  --query 'taskDefinition.taskDefinitionArn' --output text)

aws ecs update-service --cluster "$cluster" --service "$service" \
  --task-definition "$new" >/dev/null

echo "$service: $current -> $new"
