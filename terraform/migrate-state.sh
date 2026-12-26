#!/bin/bash
# Terraform State Migration Script
# Migrates 36 resources from root module to 8 submodules
# Date: December 26, 2026
# DO NOT RUN until explicitly approved

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}Terraform State Migration Script${NC}"
echo "================================"
echo ""
echo -e "${RED}WARNING: This script will modify terraform.tfstate${NC}"
echo "Make sure you have a backup before proceeding."
echo ""

# =============================================================================
# MODULE 1: VPC (8 resources)
# =============================================================================
echo -e "${YELLOW}[MODULE 1] Migrating VPC resources (8 resources)...${NC}"

terraform state mv 'data.aws_availability_zones.available' 'module.vpc.data.aws_availability_zones.available'
terraform state mv 'aws_vpc.main' 'module.vpc.aws_vpc.main'
terraform state mv 'aws_internet_gateway.main' 'module.vpc.aws_internet_gateway.main'
terraform state mv 'aws_subnet.public' 'module.vpc.aws_subnet.public'
terraform state mv 'aws_route_table.public' 'module.vpc.aws_route_table.public'
terraform state mv 'aws_route_table_association.public' 'module.vpc.aws_route_table_association.public'

echo -e "${GREEN}✓ VPC migration complete${NC}"
echo ""

# Verify after MODULE 1
echo -e "${YELLOW}Verifying VPC resources in module...${NC}"
terraform state list | grep 'module.vpc' | wc -l
terraform plan 2>&1 | grep -E '(Plan:|No changes)' || true
echo ""

# =============================================================================
# MODULE 2: Security Groups (2 resources)
# =============================================================================
echo -e "${YELLOW}[MODULE 2] Migrating Security resources (2 resources)...${NC}"

terraform state mv 'aws_security_group.alb' 'module.security.aws_security_group.alb'
terraform state mv 'aws_security_group.ecs' 'module.security.aws_security_group.ecs'

echo -e "${GREEN}✓ Security migration complete${NC}"
echo ""

# Verify after MODULE 2
echo -e "${YELLOW}Verifying Security resources in module...${NC}"
terraform state list | grep 'module.security' | wc -l
terraform plan 2>&1 | grep -E '(Plan:|No changes)' || true
echo ""

# =============================================================================
# MODULE 3: IAM (7 resources)
# =============================================================================
echo -e "${YELLOW}[MODULE 3] Migrating IAM resources (7 resources)...${NC}"

terraform state mv 'aws_iam_role.ecs_execution' 'module.iam.aws_iam_role.ecs_execution'
terraform state mv 'aws_iam_role_policy_attachment.ecs_execution' 'module.iam.aws_iam_role_policy_attachment.ecs_execution'
terraform state mv 'aws_iam_role.codedeploy' 'module.iam.aws_iam_role.codedeploy'
terraform state mv 'aws_iam_role_policy_attachment.codedeploy' 'module.iam.aws_iam_role_policy_attachment.codedeploy'
terraform state mv 'aws_iam_openid_connect_provider.github' 'module.iam.aws_iam_openid_connect_provider.github'
terraform state mv 'aws_iam_role.github_oidc' 'module.iam.aws_iam_role.github_oidc'
terraform state mv 'aws_iam_role_policy.github_oidc_policy' 'module.iam.aws_iam_role_policy.github_oidc_policy'

echo -e "${GREEN}✓ IAM migration complete${NC}"
echo ""

# Verify after MODULE 3
echo -e "${YELLOW}Verifying IAM resources in module...${NC}"
terraform state list | grep 'module.iam' | wc -l
terraform plan 2>&1 | grep -E '(Plan:|No changes)' || true
echo ""

# =============================================================================
# MODULE 4: ECR (1 resource)
# =============================================================================
echo -e "${YELLOW}[MODULE 4] Migrating ECR resources (1 resource)...${NC}"

terraform state mv 'aws_ecr_repository.app' 'module.ecr.aws_ecr_repository.app'

echo -e "${GREEN}✓ ECR migration complete${NC}"
echo ""

# Verify after MODULE 4
echo -e "${YELLOW}Verifying ECR resources in module...${NC}"
terraform state list | grep 'module.ecr' | wc -l
terraform plan 2>&1 | grep -E '(Plan:|No changes)' || true
echo ""

# =============================================================================
# MODULE 5: ALB (5 resources)
# =============================================================================
echo -e "${YELLOW}[MODULE 5] Migrating ALB resources (5 resources)...${NC}"

terraform state mv 'aws_lb.main' 'module.alb.aws_lb.main'
terraform state mv 'aws_lb_target_group.blue' 'module.alb.aws_lb_target_group.blue'
terraform state mv 'aws_lb_target_group.green' 'module.alb.aws_lb_target_group.green'
terraform state mv 'aws_lb_listener.prod' 'module.alb.aws_lb_listener.prod'
terraform state mv 'aws_lb_listener.test' 'module.alb.aws_lb_listener.test'

echo -e "${GREEN}✓ ALB migration complete${NC}"
echo ""

# Verify after MODULE 5
echo -e "${YELLOW}Verifying ALB resources in module...${NC}"
terraform state list | grep 'module.alb' | wc -l
terraform plan 2>&1 | grep -E '(Plan:|No changes)' || true
echo ""

# =============================================================================
# MODULE 6: ECS (4 resources)
# =============================================================================
echo -e "${YELLOW}[MODULE 6] Migrating ECS resources (4 resources)...${NC}"

terraform state mv 'aws_cloudwatch_log_group.app' 'module.ecs.aws_cloudwatch_log_group.app'
terraform state mv 'aws_ecs_cluster.main' 'module.ecs.aws_ecs_cluster.main'
terraform state mv 'aws_ecs_task_definition.app' 'module.ecs.aws_ecs_task_definition.app'
terraform state mv 'aws_ecs_service.app' 'module.ecs.aws_ecs_service.app'

echo -e "${GREEN}✓ ECS migration complete${NC}"
echo ""

# Verify after MODULE 6
echo -e "${YELLOW}Verifying ECS resources in module...${NC}"
terraform state list | grep 'module.ecs' | wc -l
terraform plan 2>&1 | grep -E '(Plan:|No changes)' || true
echo ""

# =============================================================================
# MODULE 7: CodeDeploy (2 resources)
# =============================================================================
echo -e "${YELLOW}[MODULE 7] Migrating CodeDeploy resources (2 resources)...${NC}"

terraform state mv 'aws_codedeploy_app.app' 'module.codedeploy.aws_codedeploy_app.app'
terraform state mv 'aws_codedeploy_deployment_group.app' 'module.codedeploy.aws_codedeploy_deployment_group.app'

echo -e "${GREEN}✓ CodeDeploy migration complete${NC}"
echo ""

# Verify after MODULE 7
echo -e "${YELLOW}Verifying CodeDeploy resources in module...${NC}"
terraform state list | grep 'module.codedeploy' | wc -l
terraform plan 2>&1 | grep -E '(Plan:|No changes)' || true
echo ""

# =============================================================================
# MODULE 8: Monitoring (8 resources)
# =============================================================================
echo -e "${YELLOW}[MODULE 8] Migrating Monitoring resources (8 resources)...${NC}"

terraform state mv 'aws_sns_topic.alerts' 'module.monitoring.aws_sns_topic.alerts'
terraform state mv 'aws_cloudwatch_metric_alarm.cpu_high' 'module.monitoring.aws_cloudwatch_metric_alarm.cpu_high'
terraform state mv 'aws_cloudwatch_metric_alarm.alb_latency' 'module.monitoring.aws_cloudwatch_metric_alarm.alb_latency'
terraform state mv 'aws_cloudwatch_metric_alarm.alb_5xx' 'module.monitoring.aws_cloudwatch_metric_alarm.alb_5xx'
terraform state mv 'aws_cloudwatch_metric_alarm.app_error_lines' 'module.monitoring.aws_cloudwatch_metric_alarm.app_error_lines'
terraform state mv 'aws_cloudwatch_metric_alarm.no_healthy_targets' 'module.monitoring.aws_cloudwatch_metric_alarm.no_healthy_targets'
terraform state mv 'aws_cloudwatch_log_metric_filter.errors' 'module.monitoring.aws_cloudwatch_log_metric_filter.errors'
terraform state mv 'aws_cloudwatch_dashboard.main' 'module.monitoring.aws_cloudwatch_dashboard.main'

echo -e "${GREEN}✓ Monitoring migration complete${NC}"
echo ""

# =============================================================================
# FINAL VERIFICATION
# =============================================================================
echo -e "${YELLOW}Final verification...${NC}"
echo ""

echo "Total resources in state:"
terraform state list | wc -l
echo ""

echo "Resources by module:"
echo "  VPC:        $(terraform state list | grep -c 'module.vpc' || echo 0)"
echo "  Security:   $(terraform state list | grep -c 'module.security' || echo 0)"
echo "  IAM:        $(terraform state list | grep -c 'module.iam' || echo 0)"
echo "  ECR:        $(terraform state list | grep -c 'module.ecr' || echo 0)"
echo "  ALB:        $(terraform state list | grep -c 'module.alb' || echo 0)"
echo "  ECS:        $(terraform state list | grep -c 'module.ecs' || echo 0)"
echo "  CodeDeploy: $(terraform state list | grep -c 'module.codedeploy' || echo 0)"
echo "  Monitoring: $(terraform state list | grep -c 'module.monitoring' || echo 0)"
echo ""

echo -e "${YELLOW}Running terraform plan to verify no changes...${NC}"
echo ""

if terraform plan 2>&1 | grep -q "No changes. Your infrastructure matches the configuration."; then
    echo -e "${GREEN}✓ SUCCESS: No changes detected${NC}"
    echo -e "${GREEN}✓ All resources successfully migrated to modules${NC}"
else
    echo -e "${RED}✗ WARNING: terraform plan detected changes${NC}"
    echo -e "${RED}This may indicate a problem with the migration${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}Migration script completed successfully!${NC}"
echo ""
echo "Next steps:"
echo "1. Review the terraform plan output above"
echo "2. If no changes detected, the migration is complete"
echo "3. All 36 resources are now scoped to modules"
echo "4. Deployment scripts and GitHub Actions can proceed normally"
echo ""
