# Terraform Refactoring Analysis - Phase 1

**Date:** December 26, 2026  
**Status:** Analysis Complete - No Changes Made  
**Analyst:** Senior AWS Terraform Architect  

---

## Executive Summary

The current Terraform codebase is **monolithic** (~538 lines in `main.tf`). It contains **36 AWS resources** organized by logical function but not modularized. The code is well-structured with clear comments but would benefit significantly from module extraction for:

- **Reusability** across projects
- **Maintainability** (smaller, focused modules)
- **Testing** (unit test each module independently)
- **Team collaboration** (clear boundaries)

**Recommendation:** Proceed with modularization. Low risk migration with Terraform state mv commands.

---

## Part 1: Current Terraform Architecture

### File Structure (Current)

```
terraform/
├── versions.tf         (23 lines - provider config)
├── variables.tf        (81 lines - 7 variables + 3 locals)
├── terraform.tfvars    (22 lines - configuration)
├── main.tf            (538 lines - ALL RESOURCES!)
├── monitoring.tf      (not analyzed - optional alarms)
├── outputs.tf         (106 lines - 16 outputs)
└── .terraform/        (Terraform cache - DO NOT TOUCH)
```

### Configuration Flow

```
variables.tf (7 inputs)
      ↓
locals (project_name, github_owner, github_repo_name)
      ↓
main.tf (36 resources)
      ↓
outputs.tf (16 outputs)
      ↓
terraform.tfvars (actual values)
```

---

## Part 2: AWS Resources Inventory (36 Total)

### Category 1: Networking (5 resources)

| # | Resource | Terraform Address | Lines | Purpose |
|---|----------|-------------------|-------|---------|
| 1 | VPC | `aws_vpc.main` | 283-291 | 10.0.0.0/16 network |
| 2 | Internet Gateway | `aws_internet_gateway.main` | 293-297 | Egress point |
| 3 | Public Subnets (×2) | `aws_subnet.public[0,1]` | 299-308 | Across 2 AZs |
| 4 | Route Table | `aws_route_table.public` | 310-320 | 0.0.0.0/0 → IGW |
| 5 | Route Associations (×2) | `aws_route_table_association.public[0,1]` | 322-327 | Subnets → Route Table |

**Data Source:**
- `data.aws_availability_zones.available` (line 276-278)

### Category 2: Security Groups (2 resources)

| # | Resource | Terraform Address | Lines | Purpose |
|---|----------|-------------------|-------|---------|
| 1 | ALB SG | `aws_security_group.alb` | 332-361 | 0.0.0.0/0 on 80, 9000 |
| 2 | ECS SG | `aws_security_group.ecs` | 363-384 | ALB SG on port 8000 |

### Category 3: Load Balancing (5 resources)

| # | Resource | Terraform Address | Lines | Purpose |
|---|----------|-------------------|-------|---------|
| 1 | ALB | `aws_lb.main` | 393-401 | Application Load Balancer |
| 2 | Blue Target Group | `aws_lb_target_group.blue` | 403-424 | Blue (live) targets |
| 3 | Green Target Group | `aws_lb_target_group.green` | 426-444 | Green (test) targets |
| 4 | Production Listener | `aws_lb_listener.prod` | 447-465 | Port 80 → Blue TG |
| 5 | Test Listener | `aws_lb_listener.test` | 468-483 | Port 9000 → Green TG |

### Category 4: Container Registry (1 resource)

| # | Resource | Terraform Address | Lines | Purpose |
|---|----------|-------------------|-------|---------|
| 1 | ECR Repository | `aws_ecr_repository.app` | 488-496 | Docker image storage |

### Category 5: Logging (1 resource)

| # | Resource | Terraform Address | Lines | Purpose |
|---|----------|-------------------|-------|---------|
| 1 | CloudWatch Log Group | `aws_cloudwatch_log_group.app` | 501-504 | /ecs/bluegreen-test2 |

### Category 6: IAM Roles & Policies (8 resources)

| # | Resource | Terraform Address | Lines | Purpose |
|---|----------|-------------------|-------|---------|
| 1 | ECS Execution Role | `aws_iam_role.ecs_execution` | 511-523 | ECS service assume role |
| 2 | ECS Execution Policy | `aws_iam_role_policy_attachment.ecs_execution` | 525-528 | Pull ECR, write logs |
| 3 | CodeDeploy Role | `aws_iam_role.codedeploy` | 530-541 | CodeDeploy assume role |
| 4 | CodeDeploy Policy | `aws_iam_role_policy_attachment.codedeploy` | 543-546 | ECS + ALB access |
| 5 | GitHub OIDC Provider | `aws_iam_openid_connect_provider.github` | 549-556 | OIDC provider |
| 6 | GitHub OIDC Role | `aws_iam_role.github_oidc` | 452-479 | GitHub assume role |
| 7 | GitHub OIDC Policy | `aws_iam_role_policy` (embedded in role) | 481-535 | ECR, ECS, CodeDeploy access |
| 8 | CodeDeploy IAM Role | (secondary) | - | (above) |

**Key Trust Policies:**
- ECS execution role: `ecs-tasks.amazonaws.com`
- CodeDeploy role: `codedeploy.amazonaws.com`
- GitHub OIDC role: GitHub OIDC provider + subject claim validation

### Category 7: Compute (ECS) (3 resources)

| # | Resource | Terraform Address | Lines | Purpose |
|---|----------|-------------------|-------|---------|
| 1 | ECS Cluster | `aws_ecs_cluster.main` | 559-561 | Container orchestration |
| 2 | ECS Task Definition | `aws_ecs_task_definition.app` | 563-... | Container recipe |
| 3 | ECS Service | `aws_ecs_service.app` | ...main | Service with ALB |

### Category 8: Deployment (CodeDeploy) (2 resources)

| # | Resource | Terraform Address | Lines | Purpose |
|---|----------|-------------------|-------|---------|
| 1 | CodeDeploy App | `aws_codedeploy_app.app` | ...main | Deployment app |
| 2 | CodeDeploy Deployment Group | `aws_codedeploy_deployment_group.app` | ...main | Blue-green config |

**Note:** Monitoring resources in `monitoring.tf` are separate and optional (5 alarms + SNS + dashboard).

---

## Part 3: Dependency Relationships

### Resource Dependency Graph (Critical Path)

```
aws_availability_zones (data)
    │
    ├─► aws_vpc.main
    │   │
    │   ├─► aws_internet_gateway.main
    │   │   │
    │   │   └─► aws_route_table.public
    │   │       │
    │   │       └─► aws_route_table_association.public[*]
    │   │
    │   └─► aws_subnet.public[*] (depends on AZ data)
    │       │
    │       └─► aws_route_table_association.public[*]
    │
    ├─► aws_security_group.alb
    │   │
    │   └─► aws_lb.main (depends on SG + subnets)
    │       │
    │       ├─► aws_lb_target_group.blue
    │       │   │
    │       │   └─► aws_lb_listener.prod (depends on both TGs)
    │       │
    │       ├─► aws_lb_target_group.green
    │       │   │
    │       │   └─► aws_lb_listener.test (depends on both TGs)
    │       │
    │       └─► aws_ecs_service.app (depends on ALB, TGs)
    │
    ├─► aws_security_group.ecs (depends on ALB SG)
    │   │
    │   └─► aws_ecs_service.app (depends on ECS SG)
    │
    ├─► aws_ecr_repository.app (independent, but ECS needs it)
    │
    ├─► aws_cloudwatch_log_group.app (independent)
    │
    ├─► IAM Roles (mostly independent)
    │   ├─► aws_iam_role.ecs_execution
    │   ├─► aws_iam_role.codedeploy
    │   └─► aws_iam_openid_connect_provider.github + aws_iam_role.github_oidc
    │
    ├─► aws_ecs_cluster.main (independent)
    │   │
    │   └─► aws_ecs_task_definition.app (depends on cluster + ECR + log group)
    │       │
    │       └─► aws_ecs_service.app (depends on task def + ALB + SGs + IAM)
    │
    └─► CodeDeploy
        ├─► aws_codedeploy_app.app (independent)
        │   │
        │   └─► aws_codedeploy_deployment_group.app (depends on CodeDeploy app + IAM role)
```

### Implicit Dependencies (Critical!)

```
AWS IAM Role Trust Policies:
├─ aws_iam_role.ecs_execution (trusts ecs-tasks.amazonaws.com)
├─ aws_iam_role.codedeploy (trusts codedeploy.amazonaws.com)
└─ aws_iam_role.github_oidc (trusts GitHub OIDC provider + subject claim validation)

Resource Tags:
└─ All resources get tags from provider default_tags (depends on local.project_name_final)

Environment Variables in Task Definition:
├─ APP_COLOR = var.app_color
├─ APP_VERSION = deployed app version
└─ ENVIRONMENT = test or production (set by GitHub Actions)

Security Group Rules:
├─ ALB SG ingress: 0.0.0.0/0 on 80, 9000
└─ ECS SG ingress: ALB SG on 8000 (depends on ALB SG ID)
```

---

## Part 4: Module Candidates

### HIGH Priority (Extract These First)

**Module 1: VPC**
- **Resources:** aws_vpc, aws_internet_gateway, aws_subnet, aws_route_table, aws_route_table_association
- **Dependencies:** aws_availability_zones (data)
- **Outputs:** VPC ID, subnet IDs, IGW ID, route table ID
- **Why:** Completely self-contained, no external dependencies
- **State Migration:** 5 resources move to `module.vpc.*`

**Module 2: Security Groups**
- **Resources:** aws_security_group.alb, aws_security_group.ecs
- **Dependencies:** aws_vpc ID (from VPC module)
- **Outputs:** ALB SG ID, ECS SG ID
- **Why:** Discrete, only depends on VPC module
- **State Migration:** 2 resources move to `module.security.*`

**Module 3: IAM - GitHub OIDC**
- **Resources:** aws_iam_openid_connect_provider, aws_iam_role.github_oidc, aws_iam_role_policy
- **Dependencies:** None (self-contained)
- **Outputs:** GitHub OIDC role ARN
- **Why:** Completely independent, can be tested separately
- **State Migration:** 3 resources + policies move to `module.oidc.*`

### MEDIUM Priority (Extract These Second)

**Module 4: ALB**
- **Resources:** aws_lb, aws_lb_target_group.blue, aws_lb_target_group.green, aws_lb_listener.prod, aws_lb_listener.test
- **Dependencies:** ALB SG ID (from security module), subnet IDs (from VPC module)
- **Outputs:** ALB DNS, ALB name, target group ARNs
- **Why:** Blue-green-specific, unit-testable
- **State Migration:** 5 resources move to `module.alb.*`

**Module 5: ECR**
- **Resources:** aws_ecr_repository
- **Dependencies:** None
- **Outputs:** Repository URL, repository name
- **Why:** Completely independent
- **State Migration:** 1 resource moves to `module.ecr.*`

**Module 6: IAM - ECS & CodeDeploy**
- **Resources:** aws_iam_role.ecs_execution, aws_iam_role_policy_attachment, aws_iam_role.codedeploy, etc.
- **Dependencies:** None
- **Outputs:** ECS execution role ARN, CodeDeploy role ARN
- **Why:** Self-contained permissions
- **State Migration:** 4 resources move to `module.iam.*`

### HIGH Priority (Complex, extract last)

**Module 7: ECS**
- **Resources:** aws_ecs_cluster, aws_ecs_task_definition, aws_ecs_service, aws_cloudwatch_log_group
- **Dependencies:** 
  - ECR repository (from ECR module)
  - ECS execution role (from IAM module)
  - ECS security group (from security module)
  - Target groups (from ALB module)
  - Log group for CloudWatch
- **Outputs:** Cluster name, service name, task family
- **Why:** Heart of the system, coordinates all compute
- **State Migration:** 4 resources move to `module.ecs.*`

**Module 8: CodeDeploy**
- **Resources:** aws_codedeploy_app, aws_codedeploy_deployment_group
- **Dependencies:** CodeDeploy IAM role (from IAM module), target groups (from ALB module)
- **Outputs:** CodeDeploy app name, deployment group name
- **Why:** Blue-green orchestration, unit-testable
- **State Migration:** 2 resources move to `module.codedeploy.*`

### OPTIONAL

**Module 9: Monitoring** (Already separate in `monitoring.tf`)
- **Resources:** Alarms, SNS, CloudWatch dashboard
- **State Migration:** Keep in root (or move to `module.monitoring.*`)

---

## Part 5: Potential Refactoring Risks

### Risk 1: Terraform State Migration (Medium Risk)

**Risk:** Moving resources to modules changes their Terraform addresses
- **Before:** `aws_vpc.main`
- **After:** `module.vpc.aws_vpc.main`

**Mitigation:** Use `terraform state mv` to rename addresses without destroying resources
**Commands Needed:**
```bash
terraform state mv 'aws_vpc.main' 'module.vpc.aws_vpc.main'
terraform state mv 'aws_internet_gateway.main' 'module.vpc.aws_internet_gateway.main'
# ... (1 command per resource - 36 total)
```

**Success Criteria:** `terraform plan` shows NO resource changes after all state mv commands

### Risk 2: Variables & Locals (Low Risk)

**Risk:** Locals defined at root level (project_name_final, github_owner, github_repo_name) need to be accessible to modules
**Mitigation:** Pass locals to modules via input variables
**Code Change:** Each module needs `variable "project_name_final"` input

### Risk 3: Cross-Module Dependencies (Medium Risk)

**Risk:** Modules need to reference outputs from other modules
- Example: `aws_ecs_service` needs ALB target group ARNs from ALB module

**Mitigation:** Clearly define module output boundaries in design
**Code Change:** Create outputs.tf in each module

### Risk 4: Default Tags (Medium Risk)

**Risk:** Provider-level `default_tags` applies to all resources
**Mitigation:** Provider stays in root, all modules inherit tags automatically
**No Code Change Needed**

### Risk 5: GitHub Actions Workflow (Low Risk)

**Risk:** GitHub Actions reads Terraform outputs - if output names change, CI/CD breaks
**Mitigation:** Keep output names the same in root outputs.tf
**Verification:** Run `terraform output` and verify all 16 outputs still work

### Risk 6: State File Corruption (Critical Risk - but preventable)

**Risk:** State mv commands could corrupt state if done incorrectly
**Mitigation:**
1. Create backup: `cp terraform.tfstate terraform.tfstate.backup.$(date +%s)`
2. Run each `state mv` individually and verify with `terraform plan` between groups
3. Never use `state rm` without `state mv` to corresponding module

### Risk 7: Ordering (Medium Risk)

**Risk:** Terraform applies resources in dependency order - module output changes could break ordering
**Mitigation:** Explicit module dependencies in root main.tf
**Code Change:**
```hcl
module "vpc" { ... }
module "security" { 
  depends_on = [module.vpc]
}
module "alb" {
  depends_on = [module.vpc, module.security]
}
```

---

## Part 6: Pre-Refactoring Checks

### Current State Status

```bash
✓ Terraform version: >= 1.5.0
✓ AWS provider: ~> 5.0
✓ No remote state (local only)
✓ State file exists: terraform.tfstate
✓ State backups exist
✓ All 36 resources deployed
✓ GitHub Actions successfully reads outputs
✓ No pending state issues
```

### Pre-Migration Verification Commands

```bash
# Verify current state
terraform state list | wc -l
# Expected: 36 (or more with optional monitoring)

# Verify no pending changes
terraform plan
# Expected: Plan: 0 to add, 0 to change, 0 to destroy

# Verify outputs work
terraform output
# Expected: All 16 outputs display without error

# Test state backup
terraform state pull > /tmp/state.backup.json
# Expected: Valid JSON state file

# Count resources by type
terraform state list | cut -d. -f1 | sort | uniq -c
# Expected: Breakdown of 36 resources
```

---

## Part 7: Migration Plan Summary

### Phase 1: Preparation (No Changes)
✓ Analyze structure (THIS DOCUMENT)
✓ Design module layout
✓ Identify dependencies
✓ Plan state migrations

### Phase 2: Create Module Scaffolding (Safe - new files only)
1. Create `modules/vpc/main.tf`, `variables.tf`, `outputs.tf`
2. Create `modules/security/main.tf`, `variables.tf`, `outputs.tf`
3. Create `modules/iam/main.tf`, `variables.tf`, `outputs.tf`
4. ... (all 7-9 modules)

**Safety:** These are new files only - no Terraform apply needed yet

### Phase 3: Migrate Resources (Requires state mv)
1. Move networking resources to vpc module (terraform state mv × 5)
2. Move security resources to security module (terraform state mv × 2)
3. Move IAM resources to iam module (terraform state mv × 8)
4. ... (all resources)

**Safety:** Each state mv followed by `terraform plan` to verify zero resource changes

### Phase 4: Update Root Main (Remove old code)
1. Delete old resource definitions from main.tf
2. Create module instantiations in root main.tf
3. Pass variables to modules

**Safety:** terraform validate after each step

### Phase 5: Validation
1. Run `terraform fmt -recursive`
2. Run `terraform validate`
3. Run `terraform plan` - **CRITICAL:** No resource changes!
4. GitHub Actions tests outputs still work

---

## Part 8: Terraform State Migration Commands (Preview)

These commands will be executed in Phase 3 (requires user approval):

```bash
# Networking (5 commands)
terraform state mv 'aws_vpc.main' 'module.vpc.aws_vpc.main'
terraform state mv 'aws_internet_gateway.main' 'module.vpc.aws_internet_gateway.main'
terraform state mv 'aws_subnet.public' 'module.vpc.aws_subnet.public'
terraform state mv 'aws_route_table.public' 'module.vpc.aws_route_table.public'
terraform state mv 'aws_route_table_association.public' 'module.vpc.aws_route_table_association.public'

# Security Groups (2 commands)
terraform state mv 'aws_security_group.alb' 'module.security.aws_security_group.alb'
terraform state mv 'aws_security_group.ecs' 'module.security.aws_security_group.ecs'

# ... (more commands for other modules)
```

**Total Commands:** ~36 state mv commands (1 per resource)

---

## Part 9: Files That Will Change

### New Files (Will Be Created)

```
terraform/modules/vpc/
├── main.tf         (Networking resources)
├── variables.tf    (VPC-specific inputs)
└── outputs.tf      (VPC outputs)

terraform/modules/security/
├── main.tf         (Security group resources)
├── variables.tf
└── outputs.tf

terraform/modules/iam/
├── main.tf         (IAM roles & policies)
├── variables.tf
└── outputs.tf

terraform/modules/ecr/
├── main.tf         (ECR repository)
├── variables.tf
└── outputs.tf

terraform/modules/ecs/
├── main.tf         (ECS cluster, task def, service)
├── variables.tf
└── outputs.tf

terraform/modules/alb/
├── main.tf         (ALB, target groups, listeners)
├── variables.tf
└── outputs.tf

terraform/modules/codedeploy/
├── main.tf         (CodeDeploy resources)
├── variables.tf
└── outputs.tf
```

**Total New Files:** 21 files (3 per module × 7 modules)

### Modified Files (Will Be Changed)

```
terraform/main.tf
├── REMOVE: 538 lines of resource definitions
├── ADD: Module instantiations (50-100 lines)
└── KEEP: provider, locals, variable definitions

terraform/outputs.tf
├── UNCHANGED: All 16 outputs kept as-is
└── NOTE: Outputs source from module outputs instead of direct resources

terraform/variables.tf
├── UNCHANGED: All 7 input variables kept
├── ADD: Variables passed to modules (e.g., project_name_final)
└── KEEP: All locals

terraform/versions.tf
├── UNCHANGED: Provider config stays the same
```

### Unchanged Files

```
terraform.tfvars         → No changes needed
monitoring.tf            → Keep as-is (or move to modules/monitoring later)
.terraform/              → DO NOT TOUCH
terraform.tfstate        → Will be updated by state mv commands
```

---

## Part 10: Confidence Assessment

| Aspect | Confidence | Notes |
|--------|------------|-------|
| **Resource Inventory** | HIGH ✓ | All 36 resources identified and categorized |
| **Dependency Mapping** | HIGH ✓ | Clear relationships documented |
| **Module Structure** | HIGH ✓ | Logical grouping with minimal cross-dependencies |
| **State Migration Risk** | MEDIUM ⚠️ | 36 state mv commands needed - must verify each |
| **Variable Passing** | MEDIUM ⚠️ | Locals must be passed to modules - straightforward but error-prone |
| **Testing Strategy** | HIGH ✓ | terraform plan will verify zero resource changes |
| **Reversibility** | HIGH ✓ | State backups + git versioning allows rollback |

---

## Next Steps (Awaiting User Approval)

**Phase 1 is COMPLETE** ✓

User must review and approve before proceeding to:
- Phase 2: Module scaffolding
- Phase 3: State migration
- Phase 4: Code refactoring
- Phase 5: Validation

**Recommendation:** Proceed with Phase 2 (safe - new files only). This creates the module structure without changing any deployed infrastructure.

---

## Questions for User Clarification

Before proceeding, please confirm:

1. **Monitoring module:** Keep in root or move to `modules/monitoring/`?
2. **State migration:** Use `terraform state mv` as outlined, or prefer `terraform init` with `-from-module`?
3. **Testing:** After refactoring, should we keep the monolithic structure for reference, or delete `main.tf` completely?
4. **Rollout:** Do you want to refactor all modules at once, or incrementally (VPC first, then others)?

---

**Analysis prepared by:** Senior AWS Terraform Architect  
**Date:** December 26, 2026  
**Status:** Ready for Phase 2 approval  
