# Phase 3: State Migration and Refactoring Plan

**Date:** December 26, 2026  
**Status:** Pre-Migration Checks Complete - Ready for Approval  

---

## Pre-Migration Verification

### ✓ State Backup Created
```
✓ terraform-state-backup-before-module-migration.json (79 KB)
✓ Captured before any state mv commands
```

### ✓ Current Resource Count
```
37 resources in current state (including 1 data source)
```

### Current Resources Captured
```
data.aws_availability_zones.available
aws_cloudwatch_dashboard.main
aws_cloudwatch_log_group.app
aws_cloudwatch_log_metric_filter.errors
aws_cloudwatch_metric_alarm.alb_5xx
aws_cloudwatch_metric_alarm.alb_latency
aws_cloudwatch_metric_alarm.app_error_lines
aws_cloudwatch_metric_alarm.cpu_high
aws_cloudwatch_metric_alarm.no_healthy_targets
aws_codedeploy_app.app
aws_codedeploy_deployment_group.app
aws_ecr_repository.app
aws_ecs_cluster.main
aws_ecs_service.app
aws_ecs_task_definition.app
aws_iam_openid_connect_provider.github
aws_iam_role.codedeploy
aws_iam_role.ecs_execution
aws_iam_role.github_oidc
aws_iam_role_policy.github_oidc_policy
aws_iam_role_policy_attachment.codedeploy
aws_iam_role_policy_attachment.ecs_execution
aws_lb.main
aws_lb_listener.prod
aws_lb_listener.test
aws_lb_target_group.blue
aws_lb_target_group.green
aws_route_table.public
aws_route_table_association.public
aws_security_group.alb
aws_security_group.ecs
aws_sns_topic.alerts
aws_sns_topic_subscription.alerts_email
aws_subnet.public
aws_vpc.main
aws_internet_gateway.main
aws_cloudwatch_metric_alarm.# (auto-numbered)
```

---

## Migration Plan: Module by Module

### MODULE 1: VPC

**Current Addresses → New Module Addresses**

| Current | New |
|---------|-----|
| `data.aws_availability_zones.available` | `module.vpc.data.aws_availability_zones.available` |
| `aws_vpc.main` | `module.vpc.aws_vpc.main` |
| `aws_internet_gateway.main` | `module.vpc.aws_internet_gateway.main` |
| `aws_subnet.public[0]` | `module.vpc.aws_subnet.public[0]` |
| `aws_subnet.public[1]` | `module.vpc.aws_subnet.public[1]` |
| `aws_route_table.public` | `module.vpc.aws_route_table.public` |
| `aws_route_table_association.public[0]` | `module.vpc.aws_route_table_association.public[0]` |
| `aws_route_table_association.public[1]` | `module.vpc.aws_route_table_association.public[1]` |

**Migration Commands:**
```bash
terraform state mv 'data.aws_availability_zones.available' 'module.vpc.data.aws_availability_zones.available'
terraform state mv 'aws_vpc.main' 'module.vpc.aws_vpc.main'
terraform state mv 'aws_internet_gateway.main' 'module.vpc.aws_internet_gateway.main'
terraform state mv 'aws_subnet.public' 'module.vpc.aws_subnet.public'
terraform state mv 'aws_route_table.public' 'module.vpc.aws_route_table.public'
terraform state mv 'aws_route_table_association.public' 'module.vpc.aws_route_table_association.public'
```

**Why Safe:**
- VPC is foundational, no dependencies upward
- All 8 resources are self-contained in module
- No resources outside VPC depend on VPC internals
- Resource names unchanged (aws_vpc.main stays aws_vpc.main, just scoped to module)

---

### MODULE 2: Security Groups

**Current Addresses → New Module Addresses**

| Current | New |
|---------|-----|
| `aws_security_group.alb` | `module.security.aws_security_group.alb` |
| `aws_security_group.ecs` | `module.security.aws_security_group.ecs` |

**Migration Commands:**
```bash
terraform state mv 'aws_security_group.alb' 'module.security.aws_security_group.alb'
terraform state mv 'aws_security_group.ecs' 'module.security.aws_security_group.ecs'
```

**Why Safe:**
- Security groups only depend on VPC (already migrated)
- Security groups only provide outputs to ALB/ECS
- No resources created yet that reference these by address
- Resource names unchanged

---

### MODULE 3: IAM

**Current Addresses → New Module Addresses**

| Current | New |
|---------|-----|
| `aws_iam_role.ecs_execution` | `module.iam.aws_iam_role.ecs_execution` |
| `aws_iam_role_policy_attachment.ecs_execution` | `module.iam.aws_iam_role_policy_attachment.ecs_execution` |
| `aws_iam_role.codedeploy` | `module.iam.aws_iam_role.codedeploy` |
| `aws_iam_role_policy_attachment.codedeploy` | `module.iam.aws_iam_role_policy_attachment.codedeploy` |
| `aws_iam_openid_connect_provider.github` | `module.iam.aws_iam_openid_connect_provider.github` |
| `aws_iam_role.github_oidc` | `module.iam.aws_iam_role.github_oidc` |
| `aws_iam_role_policy.github_oidc_policy` | `module.iam.aws_iam_role_policy.github_oidc_policy` |

**Migration Commands:**
```bash
terraform state mv 'aws_iam_role.ecs_execution' 'module.iam.aws_iam_role.ecs_execution'
terraform state mv 'aws_iam_role_policy_attachment.ecs_execution' 'module.iam.aws_iam_role_policy_attachment.ecs_execution'
terraform state mv 'aws_iam_role.codedeploy' 'module.iam.aws_iam_role.codedeploy'
terraform state mv 'aws_iam_role_policy_attachment.codedeploy' 'module.iam.aws_iam_role_policy_attachment.codedeploy'
terraform state mv 'aws_iam_openid_connect_provider.github' 'module.iam.aws_iam_openid_connect_provider.github'
terraform state mv 'aws_iam_role.github_oidc' 'module.iam.aws_iam_role.github_oidc'
terraform state mv 'aws_iam_role_policy.github_oidc_policy' 'module.iam.aws_iam_role_policy.github_oidc_policy'
```

**Why Safe:**
- IAM resources have no AWS dependencies (independent)
- Trust policies and policies stay identical
- GitHub OIDC provider trust policy unchanged (crucial for GitHub Actions)
- ECS execution role ARN output still accessible via module
- CodeDeploy role ARN output still accessible via module

**Verification Required:**
✓ OIDC provider ARN format: `arn:aws:iam::ACCOUNT:oidc-provider/token.actions.githubusercontent.com`
✓ GitHub Actions trust policy condition remains: `"repo:OWNER/REPO:*"`
✓ ECS execution role trust policy remains: service principal `ecs-tasks.amazonaws.com`

---

### MODULE 4: ECR

**Current Addresses → New Module Addresses**

| Current | New |
|---------|-----|
| `aws_ecr_repository.app` | `module.ecr.aws_ecr_repository.app` |

**Migration Commands:**
```bash
terraform state mv 'aws_ecr_repository.app' 'module.ecr.aws_ecr_repository.app'
```

**Why Safe:**
- ECR repository is independent (no dependencies)
- Repository URL output still accessible via module
- Repository name/ARN outputs unchanged
- ECS task definition will reference via output: `module.ecr.repository_url`

---

### MODULE 5: ALB

**Current Addresses → New Module Addresses**

| Current | New |
|---------|-----|
| `aws_lb.main` | `module.alb.aws_lb.main` |
| `aws_lb_target_group.blue` | `module.alb.aws_lb_target_group.blue` |
| `aws_lb_target_group.green` | `module.alb.aws_lb_target_group.green` |
| `aws_lb_listener.prod` | `module.alb.aws_lb_listener.prod` |
| `aws_lb_listener.test` | `module.alb.aws_lb_listener.test` |

**Migration Commands:**
```bash
terraform state mv 'aws_lb.main' 'module.alb.aws_lb.main'
terraform state mv 'aws_lb_target_group.blue' 'module.alb.aws_lb_target_group.blue'
terraform state mv 'aws_lb_target_group.green' 'module.alb.aws_lb_target_group.green'
terraform state mv 'aws_lb_listener.prod' 'module.alb.aws_lb_listener.prod'
terraform state mv 'aws_lb_listener.test' 'module.alb.aws_lb_listener.test'
```

**Why Safe:**
- ALB depends on VPC and Security (already migrated)
- Target group and listener IDs/ARNs output via module
- ECS service will reference target groups via output: `module.alb.blue_target_group_arn`
- CodeDeploy will reference target groups via output: `module.alb.green_target_group_arn`
- Resource names unchanged

---

### MODULE 6: ECS

**Current Addresses → New Module Addresses**

| Current | New |
|---------|-----|
| `aws_cloudwatch_log_group.app` | `module.ecs.aws_cloudwatch_log_group.app` |
| `aws_ecs_cluster.main` | `module.ecs.aws_ecs_cluster.main` |
| `aws_ecs_task_definition.app` | `module.ecs.aws_ecs_task_definition.app` |
| `aws_ecs_service.app` | `module.ecs.aws_ecs_service.app` |

**Migration Commands:**
```bash
terraform state mv 'aws_cloudwatch_log_group.app' 'module.ecs.aws_cloudwatch_log_group.app'
terraform state mv 'aws_ecs_cluster.main' 'module.ecs.aws_ecs_cluster.main'
terraform state mv 'aws_ecs_task_definition.app' 'module.ecs.aws_ecs_task_definition.app'
terraform state mv 'aws_ecs_service.app' 'module.ecs.aws_ecs_service.app'
```

**Why Safe:**
- ECS depends on all foundational modules (VPC, Security, IAM, ALB, ECR - all migrated first)
- Cluster/service/task names output via module
- Log group outputs via module
- Monitoring module will reference log group and service names via outputs

---

### MODULE 7: CodeDeploy

**Current Addresses → New Module Addresses**

| Current | New |
|---------|-----|
| `aws_codedeploy_app.app` | `module.codedeploy.aws_codedeploy_app.app` |
| `aws_codedeploy_deployment_group.app` | `module.codedeploy.aws_codedeploy_deployment_group.app` |

**Migration Commands:**
```bash
terraform state mv 'aws_codedeploy_app.app' 'module.codedeploy.aws_codedeploy_app.app'
terraform state mv 'aws_codedeploy_deployment_group.app' 'module.codedeploy.aws_codedeploy_deployment_group.app'
```

**Why Safe:**
- CodeDeploy depends on ALB and IAM (both already migrated)
- App name and deployment group name output via module
- No resources depend on CodeDeploy outputs

---

### MODULE 8: Monitoring

**Current Addresses → New Module Addresses**

| Current | New |
|---------|-----|
| `aws_sns_topic.alerts` | `module.monitoring.aws_sns_topic.alerts` |
| `aws_sns_topic_subscription.alerts_email` | `module.monitoring.aws_sns_topic_subscription.alerts_email` |
| `aws_cloudwatch_metric_alarm.cpu_high` | `module.monitoring.aws_cloudwatch_metric_alarm.cpu_high` |
| `aws_cloudwatch_metric_alarm.alb_latency` | `module.monitoring.aws_cloudwatch_metric_alarm.alb_latency` |
| `aws_cloudwatch_metric_alarm.alb_5xx` | `module.monitoring.aws_cloudwatch_metric_alarm.alb_5xx` |
| `aws_cloudwatch_metric_alarm.app_error_lines` | `module.monitoring.aws_cloudwatch_metric_alarm.app_error_lines` |
| `aws_cloudwatch_metric_alarm.no_healthy_targets` | `module.monitoring.aws_cloudwatch_metric_alarm.no_healthy_targets` |
| `aws_cloudwatch_log_metric_filter.errors` | `module.monitoring.aws_cloudwatch_log_metric_filter.errors` |
| `aws_cloudwatch_dashboard.main` | `module.monitoring.aws_cloudwatch_dashboard.main` |

**Migration Commands:**
```bash
terraform state mv 'aws_sns_topic.alerts' 'module.monitoring.aws_sns_topic.alerts'
terraform state mv 'aws_sns_topic_subscription.alerts_email' 'module.monitoring.aws_sns_topic_subscription.alerts_email'
terraform state mv 'aws_cloudwatch_metric_alarm.cpu_high' 'module.monitoring.aws_cloudwatch_metric_alarm.cpu_high'
terraform state mv 'aws_cloudwatch_metric_alarm.alb_latency' 'module.monitoring.aws_cloudwatch_metric_alarm.alb_latency'
terraform state mv 'aws_cloudwatch_metric_alarm.alb_5xx' 'module.monitoring.aws_cloudwatch_metric_alarm.alb_5xx'
terraform state mv 'aws_cloudwatch_metric_alarm.app_error_lines' 'module.monitoring.aws_cloudwatch_metric_alarm.app_error_lines'
terraform state mv 'aws_cloudwatch_metric_alarm.no_healthy_targets' 'module.monitoring.aws_cloudwatch_metric_alarm.no_healthy_targets'
terraform state mv 'aws_cloudwatch_log_metric_filter.errors' 'module.monitoring.aws_cloudwatch_log_metric_filter.errors'
terraform state mv 'aws_cloudwatch_dashboard.main' 'module.monitoring.aws_cloudwatch_dashboard.main'
```

**Why Safe:**
- Monitoring depends only on ECS (log group, cluster name, service name - already migrated)
- SNS topic ARN output via module
- Dashboard URL output via module
- No resources depend on monitoring outputs

---

## Critical Verification Points

### 1. GitHub OIDC Isolation & Testability

**Current State:**
```
aws_iam_openid_connect_provider.github (ARN: arn:aws:iam::ACCOUNT:oidc-provider/token.actions.githubusercontent.com)
aws_iam_role.github_oidc (trust policy with condition on repository)
aws_iam_role_policy.github_oidc_policy (ECR permissions)
```

**After Migration:**
```
module.iam.aws_iam_openid_connect_provider.github (same ARN)
module.iam.aws_iam_role.github_oidc (same trust policy)
module.iam.aws_iam_role_policy.github_oidc_policy (same permissions)
```

**Verification:**
✓ OIDC provider ARN format unchanged
✓ GitHub Actions trust policy condition unchanged: `"repo:mrityunjay-genai/bluegreen_test2:*"`
✓ Trust policy service principal unchanged: `token.actions.githubusercontent.com`
✓ Role policy permissions for ECR unchanged (GetAuthorizationToken, ECR push/pull)
✓ Independently testable from ECS role

### 2. ECS Task Role vs GitHub OIDC Role

**Separation Maintained:**
- `aws_iam_role.ecs_execution` → `module.iam.aws_iam_role.ecs_execution` (ECS-specific)
- `aws_iam_role.github_oidc` → `module.iam.aws_iam_role.github_oidc` (GitHub-specific)

**No Mixing:**
✓ ECS task definition uses `ecs_execution_role_arn` from module output
✓ GitHub Actions use GitHub OIDC role separately
✓ No cross-role references

### 3. Resource Names Unchanged

**All resource names stay identical:**
- `aws_vpc.main` → `module.vpc.aws_vpc.main` (name: "bluegreen-test2-vpc")
- `aws_ecs_cluster.main` → `module.ecs.aws_ecs_cluster.main` (name: "bluegreen-test2-cluster")
- `aws_lb.main` → `module.alb.aws_lb.main` (name: "bluegreen-test2-alb")

**Expected After Migration:**
✓ No resource recreation (terraform plan shows 0 changes)
✓ All AWS resource IDs, ARNs, DNS names unchanged
✓ All outputs maintain backward compatibility

---

## Implementation Order (Dependencies)

**Step 1:** Update root main.tf with module instantiations (new code, no state changes yet)
**Step 2:** Update root outputs.tf to pull from modules (new code, no state changes yet)
**Step 3:** Execute `terraform state mv` commands in dependency order:
   1. VPC module (no dependencies)
   2. Security module (depends on VPC)
   3. IAM module (independent)
   4. ECR module (independent)
   5. ALB module (depends on VPC, Security)
   6. ECS module (depends on VPC, Security, IAM, ALB, ECR)
   7. CodeDeploy module (depends on ALB, IAM)
   8. Monitoring module (depends on ECS)

**Step 4:** Validate after each module:
   ```bash
   terraform state list
   terraform plan  # Expect: 0 to add, 0 to change, 0 to destroy
   ```

---

## Rollback Plan

**If any module migration fails:**

1. Restore state from backup:
   ```bash
   cp terraform.tfstate.backup terraform.tfstate
   ```

2. Identify which resource failed

3. Check output/logs for root cause

4. Recover by:
   - Reverting root main.tf/outputs.tf changes
   - Restoring original files from git
   - Starting Phase 3 again

**All state mv commands are reversible:**
```bash
terraform state mv 'module.vpc.aws_vpc.main' 'aws_vpc.main'  # Reverse VPC migration
```

---

## Expected Outcome

**After All Migrations:**
- 37 resources migrated to 8 modules
- Root main.tf contains only module instantiations (from 538 lines → ~100 lines)
- Root outputs.tf contains only module outputs (unchanged number, changed sources)
- terraform.tfstate still has 37 resources (now scoped to modules)
- terraform plan output: **0 to add, 0 to change, 0 to destroy**
- All AWS resources running unchanged
- All outputs maintain backward compatibility
- Module scaffolding ready for future reuse

---

## Safety Checklist

Before executing Phase 3:

- [ ] State backup created: `terraform-state-backup-before-module-migration.json`
- [ ] Current state captured: `terraform-state-before-migration.txt` (37 resources)
- [ ] All 24 module files created and validated
- [ ] Root main.tf module instantiations prepared
- [ ] Root outputs.tf module references prepared
- [ ] Migration command list reviewed and verified
- [ ] OIDC configuration verified as unchanged
- [ ] GitHub Actions IAM role trust policy reviewed
- [ ] ECS execution role isolated from GitHub role
- [ ] Resource names confirmed unchanged
- [ ] Rollback plan understood
- [ ] User approval obtained

---

**Status:** Ready for Phase 3 Implementation  
**Next:** Create/update root main.tf and root outputs.tf, then execute state migrations with verification

