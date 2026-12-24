variable "aws_region" {
  description = "AWS region to deploy into (e.g., us-east-2 = Ohio)."
  type        = string
  default     = "us-east-2"
}

variable "github_repo" {
  description = "GitHub repository for OIDC (format: owner/repo). This is REQUIRED."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_-]+/[a-zA-Z0-9_.-]+$", var.github_repo))
    error_message = "github_repo must be in format: owner/repo (e.g., alice/bluegreen_deployment)"
  }
}

variable "project_name" {
  description = "Name prefix used for every resource. If empty, auto-derived from github_repo."
  type        = string
  default     = ""

  validation {
    condition     = var.project_name == "" || can(regex("^[a-z0-9_-]+$", var.project_name))
    error_message = "project_name must be lowercase alphanumeric with hyphens/underscores, or empty for auto-derivation"
  }
}

variable "container_port" {
  description = "Port the FastAPI container listens on."
  type        = number
  default     = 8000
}

variable "desired_count" {
  description = "How many Fargate tasks to run."
  type        = number
  default     = 2
}

variable "alert_email" {
  description = <<-EOT
    Where CloudWatch alarms are emailed. Leave "" to create the alarms without
    sending anything anywhere. If you do set it, AWS emails you a confirmation
    link once - click it, or you will never receive an alert.
  EOT
  type        = string
  default     = ""
}

variable "image_tag" {
  description = "ECR image tag used for the very first task definition."
  type        = string
  default     = "latest"
}

variable "app_color" {
  description = "Application color for the blue-green demo (blue or green). Change this to flip the demo."
  type        = string
  default     = "blue"

  validation {
    condition     = contains(["blue", "green"], var.app_color)
    error_message = "app_color must be either 'blue' or 'green'"
  }
}

# =============================================================================
# Local values: derived from input variables
# =============================================================================
locals {
  # Auto-derive project_name from github_repo if not explicitly set.
  # Example: "alice/bluegreen_deployment" → "alice-bluegreen-deployment"
  project_name_final = var.project_name != "" ? var.project_name : replace(var.github_repo, "/", "-")

  # Extract GitHub owner from github_repo (before the /)
  github_owner = split("/", var.github_repo)[0]

  # Extract GitHub repo name (after the /)
  github_repo_name = split("/", var.github_repo)[1]
}
