# IAM Module Variables

variable "project_name" {
  type        = string
  description = "Project name"
}

variable "github_repo" {
  type        = string
  description = "GitHub repository (owner/repo)"
}

variable "github_owner" {
  type        = string
  description = "GitHub repository owner"
}

variable "github_repo_name" {
  type        = string
  description = "GitHub repository name"
}
