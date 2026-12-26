# CodeDeploy Module Outputs

output "app_name" {
  value       = aws_codedeploy_app.app.name
  description = "CodeDeploy application name"
}

output "deployment_group_name" {
  value       = aws_codedeploy_deployment_group.app.deployment_group_name
  description = "CodeDeploy deployment group name"
}
