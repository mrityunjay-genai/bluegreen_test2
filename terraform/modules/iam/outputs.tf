# IAM Module Outputs

output "ecs_execution_role_arn" {
  value       = aws_iam_role.ecs_execution.arn
  description = "ECS task execution role ARN"
}

output "codedeploy_role_arn" {
  value       = aws_iam_role.codedeploy.arn
  description = "CodeDeploy role ARN"
}

output "github_oidc_role_arn" {
  value       = aws_iam_role.github_oidc.arn
  description = "GitHub OIDC role ARN"
}

output "github_oidc_provider_arn" {
  value       = aws_iam_openid_connect_provider.github.arn
  description = "GitHub OIDC provider ARN"
}
