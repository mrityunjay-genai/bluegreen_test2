# Monitoring Module Variables

variable "project_name" {
  type        = string
  description = "Project name"
}

variable "log_group_name" {
  type        = string
  description = "CloudWatch log group name"
}

variable "alert_email" {
  type        = string
  description = "Email for alert notifications"
  default     = ""
}

variable "ecs_cluster_name" {
  type        = string
  description = "ECS cluster name"
}

variable "ecs_service_name" {
  type        = string
  description = "ECS service name"
}
