output "app_url" {
  description = "*** THE LINK *** - production, port 80."
  value       = "http://${aws_lb.main.dns_name}"
}

output "test_url" {
  description = "Green test listener - the new version shows up here first."
  value       = "http://${aws_lb.main.dns_name}:9000"
}

output "ecr_repository_name" {
  description = "ECR repository name (for GitHub Actions workflow)"
  value       = aws_ecr_repository.app.name
}

output "ecr_repository_url" {
  description = "Docker images are pushed here."
  value       = aws_ecr_repository.app.repository_url
}

output "ecs_cluster_name" {
  description = "ECS cluster name (for GitHub Actions workflow)"
  value       = aws_ecs_cluster.main.name
}

output "ecs_service_name" {
  description = "ECS service name (for GitHub Actions workflow)"
  value       = aws_ecs_service.app.name
}

output "task_family_name" {
  description = "ECS task family name (for GitHub Actions workflow)"
  value       = aws_ecs_task_definition.app.family
}

output "codedeploy_app_name" {
  description = "CodeDeploy application name (for GitHub Actions workflow)"
  value       = aws_codedeploy_app.app.name
}

output "codedeploy_group_name" {
  description = "CodeDeploy deployment group name (for GitHub Actions workflow)"
  value       = aws_codedeploy_deployment_group.app.deployment_group_name
}

output "alb_name" {
  description = "Load balancer name (for GitHub Actions workflow)"
  value       = aws_lb.main.name
}


output "task_execution_role_arn" {
  value = aws_iam_role.ecs_execution.arn
}

output "cloudwatch_dashboard_url" {
  description = "The production dashboard - open this during a deployment."
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
}

output "log_group_name" {
  description = "aws logs tail <this> --follow"
  value       = aws_cloudwatch_log_group.app.name
}

output "alerts_topic_arn" {
  description = "Every CloudWatch alarm publishes here."
  value       = aws_sns_topic.alerts.arn
}

output "github_actions_role_arn" {
  description = "ARN of GitHub Actions OIDC role - used for CI/CD deployments."
  value       = aws_iam_role.github_oidc.arn
}

# Configuration Summary - for validation and documentation
output "project_name" {
  description = "Project name used for all resource names"
  value       = local.project_name_final
}

output "github_repo" {
  description = "GitHub repository configured for OIDC"
  value       = var.github_repo
}

output "app_color" {
  description = "Application color for blue-green demo (blue or green)"
  value       = var.app_color
}

output "configuration_summary" {
  description = "Summary of configuration for validation"
  value = {
    github_repo         = var.github_repo
    project_name        = local.project_name_final
    aws_region          = var.aws_region
    app_color           = var.app_color
    ecr_repository_name = aws_ecr_repository.app.name
    ecs_cluster_name    = aws_ecs_cluster.main.name
    task_family_name    = aws_ecs_task_definition.app.family
    codedeploy_app_name = aws_codedeploy_app.app.name
    alb_dns_name        = aws_lb.main.dns_name
  }
}
