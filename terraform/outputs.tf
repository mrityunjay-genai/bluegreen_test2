output "app_url" {
  description = "*** THE LINK *** - production, port 80."
  value       = "http://${module.alb.alb_dns_name}"
}

output "test_url" {
  description = "Green test listener - the new version shows up here first."
  value       = "http://${module.alb.alb_dns_name}:9000"
}

output "ecr_repository_name" {
  description = "ECR repository name (for GitHub Actions workflow)"
  value       = module.ecr.repository_name
}

output "ecr_repository_url" {
  description = "Docker images are pushed here."
  value       = module.ecr.repository_url
}

output "ecs_cluster_name" {
  description = "ECS cluster name (for GitHub Actions workflow)"
  value       = module.ecs.cluster_name
}

output "ecs_service_name" {
  description = "ECS service name (for GitHub Actions workflow)"
  value       = module.ecs.service_name
}

output "task_family_name" {
  description = "ECS task family name (for GitHub Actions workflow)"
  value       = module.ecs.task_family
}

output "codedeploy_app_name" {
  description = "CodeDeploy application name (for GitHub Actions workflow)"
  value       = module.codedeploy.app_name
}

output "codedeploy_group_name" {
  description = "CodeDeploy deployment group name (for GitHub Actions workflow)"
  value       = module.codedeploy.deployment_group_name
}

output "alb_name" {
  description = "Load balancer name (for GitHub Actions workflow)"
  value       = module.alb.alb_name
}

output "task_execution_role_arn" {
  value = module.iam.ecs_execution_role_arn
}

output "cloudwatch_dashboard_url" {
  description = "The production dashboard - open this during a deployment."
  value       = module.monitoring.dashboard_url
}

output "log_group_name" {
  description = "aws logs tail <this> --follow"
  value       = module.ecs.log_group_name
}

output "alerts_topic_arn" {
  description = "Every CloudWatch alarm publishes here."
  value       = module.monitoring.sns_topic_arn
}

output "github_actions_role_arn" {
  description = "ARN of GitHub Actions OIDC role - used for CI/CD deployments."
  value       = module.iam.github_oidc_role_arn
}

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
    ecr_repository_name = module.ecr.repository_name
    ecs_cluster_name    = module.ecs.cluster_name
    task_family_name    = module.ecs.task_family
    codedeploy_app_name = module.codedeploy.app_name
    alb_dns_name        = module.alb.alb_dns_name
  }
}
