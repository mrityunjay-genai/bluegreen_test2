# Terraform Refactoring - Phase 2: Module Scaffolding Design

**Date:** December 26, 2026  
**Status:** Design Document - No Code Changes Yet  
**Purpose:** Design module interfaces and dependency graph before creating files  

---

## Module Interface Design

### Module 1: VPC

**Purpose:** Manage all networking resources (VPC, subnets, route tables, IGW)

**Resources Moving Into This Module:**
```
aws_vpc.main
aws_internet_gateway.main
aws_subnet.public (count)
aws_route_table.public
aws_route_table_association.public (count)
data.aws_availability_zones.available
```

**Input Variables:**
```hcl
variable "project_name" {
  type = string
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}
```

**Outputs:**
```hcl
output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "internet_gateway_id" {
  value = aws_internet_gateway.main.id
}

output "route_table_id" {
  value = aws_route_table.public.id
}
```

**Dependencies:** None (independent module)

**Instantiation in Root:**
```hcl
module "vpc" {
  source = "./modules/vpc"
  
  project_name = local.project_name_final
}
```

---

### Module 2: Security

**Purpose:** Manage security groups (ALB and ECS)

**Resources Moving Into This Module:**
```
aws_security_group.alb
aws_security_group.ecs
```

**Input Variables:**
```hcl
variable "project_name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "container_port" {
  type = number
}
```

**Outputs:**
```hcl
output "alb_security_group_id" {
  value = aws_security_group.alb.id
}

output "ecs_security_group_id" {
  value = aws_security_group.ecs.id
}
```

**Dependencies:** VPC module

**Instantiation in Root:**
```hcl
module "security" {
  source = "./modules/security"
  
  project_name   = local.project_name_final
  vpc_id         = module.vpc.vpc_id
  container_port = var.container_port
  
  depends_on = [module.vpc]
}
```

---

### Module 3: IAM

**Purpose:** Manage all IAM roles and policies (ECS, CodeDeploy, GitHub OIDC)

**Resources Moving Into This Module:**
```
aws_iam_role.ecs_execution
aws_iam_role_policy_attachment.ecs_execution
aws_iam_role.codedeploy
aws_iam_role_policy_attachment.codedeploy
aws_iam_openid_connect_provider.github
aws_iam_role.github_oidc
aws_iam_role_policy.github_oidc_policy
```

**Input Variables:**
```hcl
variable "project_name" {
  type = string
}

variable "github_repo" {
  type = string
}

variable "github_owner" {
  type = string
}

variable "github_repo_name" {
  type = string
}
```

**Outputs:**
```hcl
output "ecs_execution_role_arn" {
  value = aws_iam_role.ecs_execution.arn
}

output "codedeploy_role_arn" {
  value = aws_iam_role.codedeploy.arn
}

output "github_oidc_role_arn" {
  value = aws_iam_role.github_oidc.arn
}

output "github_oidc_provider_arn" {
  value = aws_iam_openid_connect_provider.github.arn
}
```

**Dependencies:** None (independent module)

**Instantiation in Root:**
```hcl
module "iam" {
  source = "./modules/iam"
  
  project_name      = local.project_name_final
  github_repo       = var.github_repo
  github_owner      = local.github_owner
  github_repo_name  = local.github_repo_name
}
```

---

### Module 4: ECR

**Purpose:** Manage container registry

**Resources Moving Into This Module:**
```
aws_ecr_repository.app
```

**Input Variables:**
```hcl
variable "project_name" {
  type = string
}
```

**Outputs:**
```hcl
output "repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "repository_name" {
  value = aws_ecr_repository.app.name
}

output "repository_arn" {
  value = aws_ecr_repository.app.arn
}
```

**Dependencies:** None (independent module)

**Instantiation in Root:**
```hcl
module "ecr" {
  source = "./modules/ecr"
  
  project_name = local.project_name_final
}
```

---

### Module 5: ALB

**Purpose:** Manage load balancer, target groups, and listeners (blue-green specific)

**Resources Moving Into This Module:**
```
aws_lb.main
aws_lb_target_group.blue
aws_lb_target_group.green
aws_lb_listener.prod
aws_lb_listener.test
```

**Input Variables:**
```hcl
variable "project_name" {
  type = string
}

variable "alb_security_group_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "container_port" {
  type = number
}
```

**Outputs:**
```hcl
output "alb_dns_name" {
  value = aws_lb.main.dns_name
}

output "alb_name" {
  value = aws_lb.main.name
}

output "blue_target_group_arn" {
  value = aws_lb_target_group.blue.arn
}

output "green_target_group_arn" {
  value = aws_lb_target_group.green.arn
}
```

**Dependencies:** VPC, Security modules

**Instantiation in Root:**
```hcl
module "alb" {
  source = "./modules/alb"
  
  project_name             = local.project_name_final
  alb_security_group_id    = module.security.alb_security_group_id
  public_subnet_ids        = module.vpc.public_subnet_ids
  container_port           = var.container_port
  
  depends_on = [module.vpc, module.security]
}
```

---

### Module 6: ECS

**Purpose:** Manage container orchestration (cluster, task definition, service, logging)

**Resources Moving Into This Module:**
```
aws_ecs_cluster.main
aws_ecs_task_definition.app
aws_ecs_service.app
aws_cloudwatch_log_group.app
```

**Input Variables:**
```hcl
variable "project_name" {
  type = string
}

variable "container_port" {
  type = number
}

variable "desired_count" {
  type = number
}

variable "app_color" {
  type = string
}

variable "image_tag" {
  type = string
}

variable "ecr_repository_url" {
  type = string
}

variable "ecs_security_group_id" {
  type = string
}

variable "blue_target_group_arn" {
  type = string
}

variable "green_target_group_arn" {
  type = string
}

variable "ecs_execution_role_arn" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}
```

**Outputs:**
```hcl
output "cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "service_name" {
  value = aws_ecs_service.app.name
}

output "task_family" {
  value = aws_ecs_task_definition.app.family
}

output "log_group_name" {
  value = aws_cloudwatch_log_group.app.name
}
```

**Dependencies:** VPC, Security, IAM, ALB, ECR modules

**Instantiation in Root:**
```hcl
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
```

---

### Module 7: CodeDeploy

**Purpose:** Manage deployment orchestration (CodeDeploy app and deployment group)

**Resources Moving Into This Module:**
```
aws_codedeploy_app.app
aws_codedeploy_deployment_group.app
```

**Input Variables:**
```hcl
variable "project_name" {
  type = string
}

variable "blue_target_group_arn" {
  type = string
}

variable "green_target_group_arn" {
  type = string
}

variable "codedeploy_role_arn" {
  type = string
}

variable "alb_name" {
  type = string
}
```

**Outputs:**
```hcl
output "app_name" {
  value = aws_codedeploy_app.app.name
}

output "deployment_group_name" {
  value = aws_codedeploy_deployment_group.app.deployment_group_name
}
```

**Dependencies:** ALB, IAM modules

**Instantiation in Root:**
```hcl
module "codedeploy" {
  source = "./modules/codedeploy"
  
  project_name             = local.project_name_final
  blue_target_group_arn    = module.alb.blue_target_group_arn
  green_target_group_arn   = module.alb.green_target_group_arn
  codedeploy_role_arn      = module.iam.codedeploy_role_arn
  alb_name                 = module.alb.alb_name
  
  depends_on = [module.alb, module.iam]
}
```

---

### Module 8: Monitoring (Optional)

**Purpose:** Manage CloudWatch alarms, SNS, and dashboard

**Resources Moving Into This Module:**
```
aws_cloudwatch_metric_alarm (5 alarms)
aws_cloudwatch_log_metric_filter
aws_sns_topic
aws_cloudwatch_dashboard
```

**Input Variables:**
```hcl
variable "project_name" {
  type = string
}

variable "log_group_name" {
  type = string
}

variable "alert_email" {
  type    = string
  default = ""
}

variable "ecs_cluster_name" {
  type = string
}

variable "ecs_service_name" {
  type = string
}
```

**Outputs:**
```hcl
output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "dashboard_url" {
  value = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
}
```

**Dependencies:** ECS module (depends on log group and service names)

**Instantiation in Root:**
```hcl
module "monitoring" {
  source = "./modules/monitoring"
  
  project_name       = local.project_name_final
  log_group_name     = module.ecs.log_group_name
  alert_email        = var.alert_email
  ecs_cluster_name   = module.ecs.cluster_name
  ecs_service_name   = module.ecs.service_name
  
  depends_on = [module.ecs]
}
```

---

## Module Dependency Graph

```
┌─────────────────────────────────────────────────────────┐
│ Independent Modules (no dependencies)                   │
├─────────────────────────────────────────────────────────┤
│  • VPC module                                            │
│  • IAM module                                            │
│  • ECR module                                            │
└─────────────────────────────────────────────────────────┘
         │                    │                │
         ▼                    ▼                ▼
    ┌─────────────────────────────────────────────────┐
    │ Dependent on independent modules                │
    ├─────────────────────────────────────────────────┤
    │  • Security  (depends_on: VPC)                  │
    │  • ALB       (depends_on: VPC, Security)        │
    └─────────────────────────────────────────────────┘
         │                    │
         ▼                    ▼
    ┌─────────────────────────────────────────────────┐
    │ Higher-level modules                            │
    ├─────────────────────────────────────────────────┤
    │  • ECS       (depends_on: VPC, Security,        │
    │              IAM, ALB, ECR)                     │
    │  • CodeDeploy (depends_on: ALB, IAM)            │
    └─────────────────────────────────────────────────┘
         │
         ▼
    ┌─────────────────────────────────────────────────┐
    │ Monitoring (optional)                           │
    ├─────────────────────────────────────────────────┤
    │  • Monitoring (depends_on: ECS)                 │
    └─────────────────────────────────────────────────┘
```

**Deployment Order:**
1. VPC, IAM, ECR (parallel - no dependencies)
2. Security (depends on VPC)
3. ALB (depends on VPC, Security)
4. ECS (depends on VPC, Security, IAM, ALB, ECR)
5. CodeDeploy (depends on ALB, IAM)
6. Monitoring (depends on ECS - optional)

---

## Root main.tf Structure

```hcl
# Root Terraform Configuration with Modules

# Provider and locals stay in root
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

# Locals derived from variables
locals {
  project_name_final = var.project_name != "" ? var.project_name : replace(var.github_repo, "/", "-")
  github_owner       = split("/", var.github_repo)[0]
  github_repo_name   = split("/", var.github_repo)[1]
}

# Module instantiations
module "vpc" {
  source       = "./modules/vpc"
  project_name = local.project_name_final
}

module "security" {
  source         = "./modules/security"
  project_name   = local.project_name_final
  vpc_id         = module.vpc.vpc_id
  container_port = var.container_port
  
  depends_on = [module.vpc]
}

module "iam" {
  source            = "./modules/iam"
  project_name      = local.project_name_final
  github_repo       = var.github_repo
  github_owner      = local.github_owner
  github_repo_name  = local.github_repo_name
}

module "ecr" {
  source       = "./modules/ecr"
  project_name = local.project_name_final
}

module "alb" {
  source                   = "./modules/alb"
  project_name             = local.project_name_final
  alb_security_group_id    = module.security.alb_security_group_id
  public_subnet_ids        = module.vpc.public_subnet_ids
  container_port           = var.container_port
  
  depends_on = [module.vpc, module.security]
}

module "ecs" {
  source                 = "./modules/ecs"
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

module "codedeploy" {
  source                   = "./modules/codedeploy"
  project_name             = local.project_name_final
  blue_target_group_arn    = module.alb.blue_target_group_arn
  green_target_group_arn   = module.alb.green_target_group_arn
  codedeploy_role_arn      = module.iam.codedeploy_role_arn
  alb_name                 = module.alb.alb_name
  
  depends_on = [module.alb, module.iam]
}

module "monitoring" {
  source             = "./modules/monitoring"
  project_name       = local.project_name_final
  log_group_name     = module.ecs.log_group_name
  alert_email        = var.alert_email
  ecs_cluster_name   = module.ecs.cluster_name
  ecs_service_name   = module.ecs.service_name
  
  depends_on = [module.ecs]
}
```

---

## Root outputs.tf Structure

**All 16 outputs pull from modules instead of direct resources:**

```hcl
output "app_url" {
  description = "Production link (port 80)"
  value       = "http://${module.alb.alb_dns_name}"
}

output "test_url" {
  description = "Green test listener (port 9000)"
  value       = "http://${module.alb.alb_dns_name}:9000"
}

output "ecr_repository_name" {
  description = "ECR repository name"
  value       = module.ecr.repository_name
}

output "ecr_repository_url" {
  description = "Docker images pushed here"
  value       = module.ecr.repository_url
}

output "ecs_cluster_name" {
  description = "ECS cluster name"
  value       = module.ecs.cluster_name
}

output "ecs_service_name" {
  description = "ECS service name"
  value       = module.ecs.service_name
}

output "task_family_name" {
  description = "ECS task family name"
  value       = module.ecs.task_family
}

output "codedeploy_app_name" {
  description = "CodeDeploy application name"
  value       = module.codedeploy.app_name
}

output "codedeploy_group_name" {
  description = "CodeDeploy deployment group name"
  value       = module.codedeploy.deployment_group_name
}

output "alb_name" {
  description = "Load balancer name"
  value       = module.alb.alb_name
}

output "task_execution_role_arn" {
  description = "ECS task execution role ARN"
  value       = module.iam.ecs_execution_role_arn
}

output "cloudwatch_dashboard_url" {
  description = "CloudWatch dashboard"
  value       = module.monitoring.dashboard_url
}

output "log_group_name" {
  description = "CloudWatch log group"
  value       = module.ecs.log_group_name
}

output "alerts_topic_arn" {
  description = "SNS topic for alarms"
  value       = module.monitoring.sns_topic_arn
}

output "github_actions_role_arn" {
  description = "GitHub Actions OIDC role ARN"
  value       = module.iam.github_oidc_role_arn
}

output "configuration_summary" {
  description = "Configuration summary"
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
```

---

## Terraform State Migration Commands

**After module files are created but BEFORE running terraform apply:**

```bash
# Verify current state has all resources
terraform state list | wc -l
# Expected: 36+ resources

# VPC Module (5 commands)
terraform state mv 'aws_vpc.main' 'module.vpc.aws_vpc.main'
terraform state mv 'aws_internet_gateway.main' 'module.vpc.aws_internet_gateway.main'
terraform state mv 'aws_subnet.public' 'module.vpc.aws_subnet.public'
terraform state mv 'aws_route_table.public' 'module.vpc.aws_route_table.public'
terraform state mv 'aws_route_table_association.public' 'module.vpc.aws_route_table_association.public'

# Security Module (2 commands)
terraform state mv 'aws_security_group.alb' 'module.security.aws_security_group.alb'
terraform state mv 'aws_security_group.ecs' 'module.security.aws_security_group.ecs'

# IAM Module (7 commands)
terraform state mv 'aws_iam_role.ecs_execution' 'module.iam.aws_iam_role.ecs_execution'
terraform state mv 'aws_iam_role_policy_attachment.ecs_execution' 'module.iam.aws_iam_role_policy_attachment.ecs_execution'
terraform state mv 'aws_iam_role.codedeploy' 'module.iam.aws_iam_role.codedeploy'
terraform state mv 'aws_iam_role_policy_attachment.codedeploy' 'module.iam.aws_iam_role_policy_attachment.codedeploy'
terraform state mv 'aws_iam_openid_connect_provider.github' 'module.iam.aws_iam_openid_connect_provider.github'
terraform state mv 'aws_iam_role.github_oidc' 'module.iam.aws_iam_role.github_oidc'
terraform state mv 'aws_iam_role_policy.github_oidc_policy' 'module.iam.aws_iam_role_policy.github_oidc_policy'

# ECR Module (1 command)
terraform state mv 'aws_ecr_repository.app' 'module.ecr.aws_ecr_repository.app'

# ALB Module (5 commands)
terraform state mv 'aws_lb.main' 'module.alb.aws_lb.main'
terraform state mv 'aws_lb_target_group.blue' 'module.alb.aws_lb_target_group.blue'
terraform state mv 'aws_lb_target_group.green' 'module.alb.aws_lb_target_group.green'
terraform state mv 'aws_lb_listener.prod' 'module.alb.aws_lb_listener.prod'
terraform state mv 'aws_lb_listener.test' 'module.alb.aws_lb_listener.test'

# ECS Module (4 commands)
terraform state mv 'aws_ecs_cluster.main' 'module.ecs.aws_ecs_cluster.main'
terraform state mv 'aws_ecs_task_definition.app' 'module.ecs.aws_ecs_task_definition.app'
terraform state mv 'aws_ecs_service.app' 'module.ecs.aws_ecs_service.app'
terraform state mv 'aws_cloudwatch_log_group.app' 'module.ecs.aws_cloudwatch_log_group.app'

# CodeDeploy Module (2 commands)
terraform state mv 'aws_codedeploy_app.app' 'module.codedeploy.aws_codedeploy_app.app'
terraform state mv 'aws_codedeploy_deployment_group.app' 'module.codedeploy.aws_codedeploy_deployment_group.app'

# Monitoring Module (5 commands - if moving monitoring.tf)
terraform state mv 'aws_cloudwatch_metric_alarm.cpu_high' 'module.monitoring.aws_cloudwatch_metric_alarm.cpu_high'
terraform state mv 'aws_cloudwatch_metric_alarm.alb_latency' 'module.monitoring.aws_cloudwatch_metric_alarm.alb_latency'
terraform state mv 'aws_cloudwatch_metric_alarm.alb_5xx' 'module.monitoring.aws_cloudwatch_metric_alarm.alb_5xx'
terraform state mv 'aws_cloudwatch_metric_alarm.app_error_lines' 'module.monitoring.aws_cloudwatch_metric_alarm.app_error_lines'
terraform state mv 'aws_cloudwatch_metric_alarm.no_healthy_targets' 'module.monitoring.aws_cloudwatch_metric_alarm.no_healthy_targets'
terraform state mv 'aws_cloudwatch_log_metric_filter.errors' 'module.monitoring.aws_cloudwatch_log_metric_filter.errors'
terraform state mv 'aws_sns_topic.alerts' 'module.monitoring.aws_sns_topic.alerts'
terraform state mv 'aws_cloudwatch_dashboard.main' 'module.monitoring.aws_cloudwatch_dashboard.main'

# After all state mv commands
terraform plan
# Expected: Plan: 0 to add, 0 to change, 0 to destroy
```

---

## Changes to terraform.tfvars

**NO CHANGES REQUIRED** ✓

The `terraform.tfvars` file remains exactly the same:
```hcl
github_repo = "mrityunjay-genai/bluegreen_test2"
aws_region = "us-east-2"
project_name = "bluegreen-test2"
desired_count = 2
app_color = "blue"
```

All variables are still at root level and passed to modules as inputs.

---

## Changes to variables.tf

**NO BREAKING CHANGES** ✓

The root `variables.tf` file needs no changes to its input variables - all 7 original variables stay:
- `aws_region`
- `github_repo`
- `project_name`
- `container_port`
- `desired_count`
- `alert_email`
- `image_tag`
- `app_color`

The locals also stay the same.

---

## Module File Structure (Scaffolding)

Each module will have this structure:

```
modules/
├── vpc/
│   ├── main.tf         (Networking resources)
│   ├── variables.tf    (VPC-specific inputs)
│   └── outputs.tf      (VPC-specific outputs)
│
├── security/
│   ├── main.tf         (Security groups)
│   ├── variables.tf
│   └── outputs.tf
│
├── iam/
│   ├── main.tf         (All IAM roles & policies)
│   ├── variables.tf
│   └── outputs.tf
│
├── ecr/
│   ├── main.tf         (ECR repository)
│   ├── variables.tf
│   └── outputs.tf
│
├── alb/
│   ├── main.tf         (ALB, TGs, listeners)
│   ├── variables.tf
│   └── outputs.tf
│
├── ecs/
│   ├── main.tf         (Cluster, task def, service, logs)
│   ├── variables.tf
│   └── outputs.tf
│
├── codedeploy/
│   ├── main.tf         (CodeDeploy app & deployment group)
│   ├── variables.tf
│   └── outputs.tf
│
└── monitoring/
    ├── main.tf         (Alarms, SNS, dashboard)
    ├── variables.tf
    └── outputs.tf
```

---

## Next Steps (Phase 2 Deliverable)

This document outlines:
✓ All 8 module interfaces (inputs, outputs, dependencies)
✓ Dependency graph showing deployment order
✓ Root main.tf structure with module instantiations
✓ Root outputs.tf pulling from modules
✓ All 36+ terraform state mv commands
✓ No changes needed to terraform.tfvars or variables.tf

**Phase 2 is ready for:**
1. Create the module scaffolding files (8 modules × 3 files = 24 new files)
2. Update root main.tf with module instantiations (remove old resources)
3. Update root outputs.tf to pull from modules

**Phase 3 (after user approval):**
1. Run terraform state mv commands
2. Run terraform validate & terraform plan
3. Verify zero resource changes

---

**Status:** Design Complete - Awaiting User Approval  
**Changes Made:** None - this is design only  
**Files to Create:** 24 module scaffolding files  
**Files to Modify:** 2 root files (main.tf, outputs.tf)  
**terraform.tfvars:** No changes  
**terraform apply:** Not run yet  

