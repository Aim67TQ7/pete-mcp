variable "name" {
  description = "Base name for every resource."
  type        = string
  default     = "pete-mcp"
}

variable "environment" {
  description = "Deployment environment name, used in tags and the GATEWAY_ENV setting."
  type        = string
  default     = "production"
}

variable "region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.40.0.0/16"
}

variable "github_repository" {
  description = "GitHub repository allowed to deploy, as owner/name."
  type        = string
  default     = "Aim67TQ7/pete-mcp"
}

variable "image_tag" {
  description = "Image tag for the first apply. The deploy pipeline replaces it on every release."
  type        = string
  default     = "bootstrap"
}

variable "public_url" {
  description = "Public HTTPS URL of the gateway. Leave empty to use the load balancer address."
  type        = string
  default     = ""
}

variable "certificate_arn" {
  description = "ACM certificate ARN. When set, the load balancer serves HTTPS and redirects HTTP."
  type        = string
  default     = ""
}

variable "secret_names" {
  description = "Environment variables delivered to the containers from SSM Parameter Store."
  type        = list(string)
  default     = ["DATABASE_URL"]
}

variable "gateway_min_count" {
  description = "Minimum number of gateway tasks."
  type        = number
  default     = 1
}

variable "gateway_max_count" {
  description = "Maximum number of gateway tasks."
  type        = number
  default     = 4
}

variable "task_cpu" {
  description = "Fargate CPU units per task."
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "Fargate memory (MiB) per task."
  type        = number
  default     = 512
}

variable "log_retention_days" {
  description = "CloudWatch log retention."
  type        = number
  default     = 30
}

variable "alarm_email" {
  description = "Email address subscribed to alarms. Leave empty to create alarms without a subscription."
  type        = string
  default     = ""
}
