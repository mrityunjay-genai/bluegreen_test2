# VPC Module Variables

variable "project_name" {
  type        = string
  description = "Project name used for resource naming"
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for VPC"
  default     = "10.0.0.0/16"
}
