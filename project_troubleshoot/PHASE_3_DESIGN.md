# Phase 3 Design: Single Configuration Entry Point

**Principle**: User edits only `terraform/terraform.tfvars` - everything else derives from it.

**Goal**: After cloning, user should need to edit exactly ONE file, then run `./deploy.sh`

---

## Current Problem

Today, hardcoded values are scattered across:
1. `deploy.sh` - line 39: `GITHUB_REPO="mrityunjay-genai/bluegreen_test2"`
2. `terraform/variables.tf` - line 45: `default = "mrityunjay-genai/bluegreen_test"`
3. `.github/workflows/deploy.yml` - lines 18-25: ECR_REPOSITORY, ECS_CLUSTER, etc.

**New user must edit**: 3 files  
**Current user friction**: High

---

## Desired Architecture

### Single Entry Point: `terraform/terraform.tfvars`

```hcl
# terraform/terraform.tfvars
github_repo = "alice/bluegreen_deployment"
aws_region  = "eu-west-1"  # optional
project_name = "myapp"      # optional (derived from github_repo if not set)
```

**User edits**: Only this file  
**Everything else**: Derives automatically

---

## Information Flow

```
User edits: terraform.tfvars
              ↓
         github_repo = "alice/bluegreen_deployment"
              ↓
Terraform reads terraform.tfvars
              ↓
Terraform creates:
  - ECR repository: alice-bluegreen-deployment
  - ECS cluster: alice-bluegreen-deployment-cluster
  - CodeDeploy app: alice-bluegreen-deployment-app
  - IAM OIDC role (trusts github.com/alice/bluegreen_deployment)
              ↓
Terraform outputs all values:
  - ecr_repository_name
  - ecs_cluster_name
  - ecs_service_name
  - task_family_name
  - codedeploy_app_name
  - codedeploy_group_name
  - alb_name
  - github_actions_role_arn
              ↓
deploy.sh reads terraform outputs
              ↓
deploy.sh sets GitHub secret: AWS_ROLE_ARN
              ↓
GitHub Actions reads: AWS_ROLE_ARN secret
              ↓
GitHub Actions uses it to assume role
              ↓
Deploy succeeds
```

---

## Design Decisions

### Decision 1: What Goes in terraform.tfvars?

**REQUIRED** (user must set):
- `github_repo` - format: "owner/repo"

**OPTIONAL WITH SMART DEFAULTS**:
- `aws_region` - default: "us-east-2"
- `project_name` - default: derived from github_repo (e.g., "alice-bluegreen-deployment")
- `alert_email` - default: ""
- `desired_count` - default: 2

---

### Decision 2: Resource Naming Convention

Today: All resources named `bluegreen-*`

**Problem**: If user changes `project_name`, resources are misnamed

**Solution**: All resource names use `var.project_name`

**New naming**:
- ECR: `${var.project_name}`
- ECS Cluster: `${var.project_name}-cluster`
- ECS Service: `${var.project_name}-service`
- Task family: `${var.project_name}-task`
- CodeDeploy app: `${var.project_name}-app`
- CodeDeploy group: `${var.project_name}-dg`
- ALB: `${var.project_name}-alb`

---

### Decision 3: Derive project_name Intelligently

If user provides:
```hcl
github_repo = "alice/bluegreen_deployment"
# project_name not set
```

**Default logic in variables.tf**:
```hcl
variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
  default     = ""  # Empty triggers auto-derivation
}

locals {
  # If project_name empty, derive from github_repo
  project_name_final = var.project_name != "" ? var.project_name : (
    # Extract from "owner/repo" → "owner-repo"
    replace(var.github_repo, "/", "-")
  )
}
```

**Result**: 
- `alice/bluegreen_deployment` → `alice-bluegreen_deployment` as project_name
- Or user can override: `project_name = "myapp"` → `myapp`

---

### Decision 4: How deploy.sh Gets Configuration

**Current**: deploy.sh has hardcoded values

**New**: deploy.sh reads from terraform.tfvars

```bash
# deploy.sh will do:
source terraform/terraform.tfvars 2>/dev/null || {
    # terraform.tfvars doesn't exist
    if [[ "$CREATE_TFVARS" == true ]]; then
        # Create it interactively
        cat > terraform/terraform.tfvars << EOF
github_repo = "$(git config user.name)/bluegreen_deployment"
EOF
    else
        die "terraform/terraform.tfvars not found. Run: ./deploy.sh --create-tfvars"
    fi
}

# Now GITHUB_REPO comes from tfvars, not hardcoded
GITHUB_REPO=$(grep "github_repo" terraform/terraform.tfvars | cut -d'"' -f2)
```

---

### Decision 5: GitHub Actions Environment Variables

**Current**: Hardcoded in workflow (bluegreen, bluegreen-cluster, etc.)

**Problem**: Workflow doesn't have access to Terraform runtime values

**Solution Options**:

**Option A**: Keep workflow env vars hardcoded, document sync with terraform.tfvars
- Pro: Simple, no workflow changes
- Con: User must keep them in sync manually

**Option B**: Make workflow read from GitHub vars
- Pro: Automatic sync
- Con: Requires GitHub org settings/vars feature

**Option C (CHOSEN)**: Make resource names consistent with project_name, let user handle sync
- Pro: Documentation + validation script can check
- Con: User must keep them in sync

**For Phase 3**: 
- Document which workflow vars must match which terraform variables
- Create a validation script: `scripts/validate-config.sh`
- Script checks workflow env vars match Terraform outputs

**For Phase 3+**: Consider GitHub vars API if needed

---

### Decision 6: GitHub OIDC Trust Policy

Today: Terraform creates OIDC role trusting specific repo

**Current default**: `mrityunjay-genai/bluegreen_test`

**Problem**: New user has different repo, role doesn't trust it

**Solution**: 
```hcl
# In Terraform, the OIDC trust policy uses var.github_repo
# Trust policy: Principal = github.com/{{ var.github_repo }}
# deploy.sh verifies this matches $(git remote get-url origin)
```

**When user forks to alice/bluegreen_deployment**:
1. User sets `github_repo = "alice/bluegreen_deployment"` in terraform.tfvars
2. Terraform creates OIDC role trusting `github.com/alice/bluegreen_deployment`
3. deploy.sh verifies: git repo matches terraform.tfvars github_repo
4. GitHub Actions can assume the role

---

## Phase 3 Implementation Plan

### File 1: terraform/variables.tf
**Changes**:
1. Make `github_repo` a **required variable** (remove default or add validation)
2. Add `locals` block to derive `project_name` from `github_repo` if needed
3. Add validation rules: github_repo format, aws_region valid, etc.

### File 2: terraform/main.tf
**Changes**:
1. Verify all resource names use `local.project_name_final` (instead of "bluegreen")
2. OIDC role trust policy uses `var.github_repo`
3. All outputs export resource names and IDs

### File 3: terraform/outputs.tf
**Changes** (verify existing):
1. Output all resource names (for validation)
2. Output GitHub OIDC role ARN (for deploy.sh to use)
3. Output configuration summary (for user validation)

### File 4: terraform/terraform.tfvars.example
**New file** - Template for users:
```hcl
# REQUIRED: Your GitHub repository (format: owner/repo)
github_repo = "YOUR-USERNAME/bluegreen_deployment"

# OPTIONAL: AWS region (default: us-east-2)
# aws_region = "us-east-2"

# OPTIONAL: Resource name prefix (default: derived from github_repo)
# project_name = "myapp"
```

### File 5: scripts/validate-config.sh
**New file** - Validates terraform.tfvars matches workflow and git:
```bash
#!/bin/bash
# Check 1: terraform.tfvars exists
# Check 2: github_repo in tfvars matches git remote URL
# Check 3: project_name can be derived correctly
# Check 4: Workflow env vars match Terraform resource names
# Check 5: IAM role trusts correct repository
```

### File 6: deploy.sh
**Changes**:
1. Add `--create-tfvars` flag to generate terraform.tfvars interactively
2. Auto-detect GitHub repo from git remote if not in tfvars
3. Read GITHUB_REPO from terraform.tfvars instead of hardcoding
4. Validate terraform.tfvars exists before proceeding
5. Call validation script before Terraform apply

---

## User Experience After Phase 3

### New User Workflow

```bash
# 1. Clone
git clone https://github.com/alice/bluegreen_deployment
cd bluegreen_deployment

# 2. Option A: Create tfvars interactively
./deploy.sh --create-tfvars
# Script asks:
#   GitHub repo? [alice/bluegreen_deployment]  ← auto-detected from git
#   AWS region? [us-east-2]
#   Project name? [alice-bluegreen-deployment]  ← auto-derived
# Creates: terraform/terraform.tfvars

# 3. Deploy
./deploy.sh --skip-tests

# 4. Done! Resources created with names matching github_repo
```

### Alternative: Manual Edit

```bash
# 1. Clone
git clone https://github.com/alice/bluegreen_deployment
cd bluegreen_deployment

# 2. Copy template
cp terraform/terraform.tfvars.example terraform/terraform.tfvars

# 3. Edit one file
vim terraform/terraform.tfvars
# Change: github_repo = "alice/bluegreen_deployment"

# 4. Deploy
./deploy.sh --skip-tests

# 5. Done!
```

---

## Success Criteria for Phase 3

✓ User only edits `terraform/terraform.tfvars`  
✓ All Terraform resource names derived from `project_name`  
✓ `project_name` auto-derived from `github_repo` if not set  
✓ OIDC role trust policy uses `var.github_repo`  
✓ Terraform outputs all resource names (for validation)  
✓ deploy.sh reads GITHUB_REPO from terraform.tfvars  
✓ Validation script checks config consistency  
✓ No editing of deploy.sh needed by user  
✓ No editing of workflow needed by user  
✓ No other files need customization  

---

## Configuration Validation

After `terraform apply`, validation script runs:

```bash
./scripts/validate-config.sh

Checking configuration consistency:
  ✓ terraform.tfvars exists
  ✓ github_repo matches git remote origin
  ✓ project_name correctly derived
  ✓ Terraform outputs match workflow env vars
  ✓ IAM role trusts github.com/alice/bluegreen_deployment
  ✓ ECR repository name: alice-bluegreen-deployment
  ✓ ECS cluster name: alice-bluegreen-deployment-cluster
  ✓ CodeDeploy app name: alice-bluegreen-deployment-app
  ✓ OIDC role ARN: arn:aws:iam::123456789012:role/github-oidc-role

All validations passed! Ready to deploy.
```

---

## Workflow Synchronization (Phase 3 Note)

Workflow env vars (bluegreen-*, etc.) must match Terraform outputs.

**How to handle**:

**Option 1 (Simple)**: 
- Document in README that if user changes project_name, they must also update workflow
- Validation script will catch mismatch
- User gets clear error message

**Option 2 (Better)**: 
- Create GitHub Actions workflow that reads Terraform outputs
- Pass them as inputs to actual workflow
- More complex, deferred to Phase 3+ or separate PR

**Phase 3 will use Option 1**: Document + validation script

---

## Key Design Points

| Item | Approach | Benefit |
|------|----------|---------|
| Configuration file | Single: terraform.tfvars | Minimal user friction |
| Resource naming | Derived from project_name | Consistent, automated |
| project_name | Auto-derived if not set | Smart defaults |
| OIDC trust | Uses var.github_repo | Auto-corrects for new repos |
| Validation | Script checks all configs | Catches misconfigurations |
| Workflow vars | Document + validate | No duplicated configuration |
| deploy.sh | Reads terraform.tfvars | No hardcoded values |

---

**Phase 3 Ready**: All design decisions documented  
**Implementation**: Can proceed to code changes

Approve design to continue?
