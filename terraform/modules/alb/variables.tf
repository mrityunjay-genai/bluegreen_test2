# ALB Module Variables

variable "project_name" {
  type        = string
  description = "Project name"
}

variable "alb_security_group_id" {
  type        = string
  description = "ALB security group ID"
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "Public subnet IDs"
}

variable "container_port" {
  type        = number
  description = "Container port"
}
