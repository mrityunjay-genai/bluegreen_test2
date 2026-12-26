# CodeDeploy Module Variables

variable "project_name" {
  type        = string
  description = "Project name"
}

variable "blue_target_group_arn" {
  type        = string
  description = "Blue target group ARN"
}

variable "green_target_group_arn" {
  type        = string
  description = "Green target group ARN"
}

variable "codedeploy_role_arn" {
  type        = string
  description = "CodeDeploy role ARN"
}

variable "alb_name" {
  type        = string
  description = "ALB name"
}

variable "ecs_cluster_name" {
  type        = string
  description = "ECS cluster name"
}

variable "ecs_service_name" {
  type        = string
  description = "ECS service name"
}

variable "prod_listener_arn" {
  type        = string
  description = "Production listener ARN"
}

variable "test_listener_arn" {
  type        = string
  description = "Test listener ARN"
}
