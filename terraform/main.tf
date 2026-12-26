# =============================================================================
# Blue-Green Deployment on AWS ECS Fargate - Modularized
# Resources are organized into reusable modules for maintainability and reuse.
# =============================================================================

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = local.project_name_final
      ManagedBy = "Terraform"
    }
  }
}

# =============================================================================
# MODULE 1: VPC - Networking (VPC, IGW, Subnets, Route Tables)
# =============================================================================
module "vpc" {
  source = "./modules/vpc"

  project_name = local.project_name_final
}

# =============================================================================
# MODULE 2: Security - Security Groups (ALB and ECS)
# =============================================================================
module "security" {
  source = "./modules/security"

  project_name   = local.project_name_final
  vpc_id         = module.vpc.vpc_id
  container_port = var.container_port

  depends_on = [module.vpc]
}

# =============================================================================
# MODULE 3: IAM - Roles and Policies (ECS, CodeDeploy, GitHub OIDC)
# =============================================================================
module "iam" {
  source = "./modules/iam"

  project_name     = local.project_name_final
  github_repo      = var.github_repo
  github_owner     = local.github_owner
  github_repo_name = local.github_repo_name
}

# =============================================================================
# MODULE 4: ECR - Container Registry
# =============================================================================
module "ecr" {
  source = "./modules/ecr"

  project_name = local.project_name_final
}

# =============================================================================
# MODULE 5: ALB - Load Balancer, Target Groups, Listeners
# =============================================================================
module "alb" {
  source = "./modules/alb"

  project_name          = local.project_name_final
  alb_security_group_id = module.security.alb_security_group_id
  public_subnet_ids     = module.vpc.public_subnet_ids
  container_port        = var.container_port

  depends_on = [module.vpc, module.security]
}

# =============================================================================
# MODULE 6: ECS - Cluster, Task Definition, Service, Logging
# =============================================================================
module "ecs" {
  source = "./modules/ecs"

  project_name           = local.project_name_final
  container_port         = var.container_port
  desired_count          = var.desired_count
  app_color              = var.app_color
  image_tag              = var.image_tag
  ecr_repository_url     = module.ecr.repository_url
  ecs_security_group_id  = module.security.ecs_security_group_id
  blue_target_group_arn  = module.alb.blue_target_group_arn
  green_target_group_arn = module.alb.green_target_group_arn
  ecs_execution_role_arn = module.iam.ecs_execution_role_arn
  public_subnet_ids      = module.vpc.public_subnet_ids

  depends_on = [module.vpc, module.security, module.iam, module.alb, module.ecr]
}

# =============================================================================
# MODULE 7: CodeDeploy - Deployment Orchestration
# =============================================================================
module "codedeploy" {
  source = "./modules/codedeploy"

  project_name           = local.project_name_final
  blue_target_group_arn  = module.alb.blue_target_group_arn
  green_target_group_arn = module.alb.green_target_group_arn
  codedeploy_role_arn    = module.iam.codedeploy_role_arn
  alb_name               = module.alb.alb_name
  ecs_cluster_name       = module.ecs.cluster_name
  ecs_service_name       = module.ecs.service_name
  prod_listener_arn      = module.alb.prod_listener_arn
  test_listener_arn      = module.alb.test_listener_arn

  depends_on = [module.alb, module.iam, module.ecs]
}

# =============================================================================
# MODULE 8: Monitoring - CloudWatch Alarms, SNS, Dashboard
# =============================================================================
module "monitoring" {
  source = "./modules/monitoring"

  project_name     = local.project_name_final
  log_group_name   = module.ecs.log_group_name
  alert_email      = var.alert_email
  ecs_cluster_name = module.ecs.cluster_name
  ecs_service_name = module.ecs.service_name

  depends_on = [module.ecs]
}
