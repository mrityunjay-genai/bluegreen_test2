# ECS Module Variables

variable "project_name" {
  type        = string
  description = "Project name"
}

variable "container_port" {
  type        = number
  description = "Container port"
}

variable "desired_count" {
  type        = number
  description = "Desired task count"
}

variable "app_color" {
  type        = string
  description = "App color (blue or green)"
}

variable "image_tag" {
  type        = string
  description = "Docker image tag"
}

variable "ecr_repository_url" {
  type        = string
  description = "ECR repository URL"
}

variable "ecs_security_group_id" {
  type        = string
  description = "ECS security group ID"
}

variable "blue_target_group_arn" {
  type        = string
  description = "Blue target group ARN"
}

variable "green_target_group_arn" {
  type        = string
  description = "Green target group ARN"
}

variable "ecs_execution_role_arn" {
  type        = string
  description = "ECS task execution role ARN"
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "Public subnet IDs"
}
