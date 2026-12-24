# Files to Modify - By Phase

## Phase 1: Baseline ✅ COMPLETE
- Created: `project_troubleshoot/PHASE_1_ANALYSIS.md`

---

## Phase 2: GitHub Actions OIDC Auth
**Status**: NOT STARTED

### File 1: `.github/workflows/deploy.yml`
**Changes**:
1. Add `role-to-assume` parameter using `AWS_ROLE_ARN` secret
2. Remove `aws-access-key-id` and `aws-secret-access-key`
3. Keep `id-token: write` permission
4. Convert hardcoded environment variables to use Terraform outputs via GitHub environment file
5. Support any GitHub repository (use `github.repository` context)

**Current Lines to Change**:
- Line 70-71: Permissions (keep `id-token: write`, remove credentials auth)
- Lines 18-25: Move env vars to either inputs or outputs from Terraform
- Lines 87-89: Replace credentials with OIDC role assumption

**New File**: `.github/workflows/outputs.json` (optional, for passing Terraform values)

---

## Phase 3: Terraform Parameterization
**Status**: NOT STARTED

### File 1: `terraform/variables.tf`
**Changes**:
1. Make `github_repo` a **required variable** (remove default or add validation)
2. Add `aws_account_id` variable (optional, can auto-detect)
3. Remove hardcoded defaults where sensible
4. Add validation rules for github_repo format

**Current Lines**:
- Line 45: Change `default = "mrityunjay-genai/bluegreen_test"` → remove default

**New validation**:
```hcl
variable "github_repo" {
  description = "GitHub repository for OIDC (format: owner/repo)"
  type        = string
  
  validation {
    condition     = can(regex("^[a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+$", var.github_repo))
    error_message = "github_repo must be in format: owner/repo"
  }
}
```

### File 2: `terraform/main.tf`
**Changes**:
1. Verify all resource names use `var.project_name`
2. No hardcoded "bluegreen-cluster", "bluegreen-app", etc.
3. OIDC trust policy should use `var.github_repo`

**Lines to verify**:
- OIDC provider configuration (search for "github" in main.tf)
- ECS cluster name (should be `${var.project_name}-cluster`)
- CodeDeploy app name (should be `${var.project_name}-app`)

### File 3 (NEW): `terraform/terraform.tfvars.example`
**Content**:
```hcl
# REQUIRED: Your GitHub repository (format: owner/repo)
github_repo = "YOUR-USERNAME/bluegreen_deployment"

# OPTIONAL: AWS region (default: us-east-2)
# aws_region = "us-east-2"

# OPTIONAL: Project name prefix for all resources (default: bluegreen)
# project_name = "bluegreen"

# OPTIONAL: Number of Fargate tasks (default: 2)
# desired_count = 2

# OPTIONAL: Alert email for CloudWatch alarms (default: empty)
# alert_email = ""
```

---

## Phase 4: deploy.sh Improvements
**Status**: NOT STARTED

### File: `deploy.sh`
**Changes**:
1. Auto-detect GitHub repository from `git remote get-url origin`
2. Add `--create-tfvars` flag to generate `terraform/terraform.tfvars`
3. Add `--github-repo` flag to override auto-detection
4. Remove hardcoded `GITHUB_REPO` on line 39
5. Remove hardcoded region from line 38 (make it configurable)
6. Add validation that `terraform/terraform.tfvars` exists before proceeding
7. Remove manual GitHub secret creation (OIDC doesn't need it)

**Current Lines to Change**:
- Line 38: `REGION="us-east-2"` → Make configurable, detect from tfvars
- Line 39: `GITHUB_REPO="mrityunjay-genai/bluegreen_test2"` → Auto-detect from git
- Line 229: Modify/remove secret setting (not needed for OIDC)
- Lines 46-58: Add `--create-tfvars` and `--github-repo` options

**New Logic**:
```bash
# Auto-detect GitHub repo
if [[ -z "$GITHUB_REPO" ]]; then
    REMOTE_URL=$(git remote get-url origin)
    # Extract owner/repo from https or ssh URL
    GITHUB_REPO=$(echo "$REMOTE_URL" | sed -E 's|.*[:/]([^/]+)/([^/]+?)(\.git)?$|\1/\2|')
fi

# Create terraform.tfvars if --create-tfvars is passed
if [[ "$CREATE_TFVARS" == true ]]; then
    # Generate terraform.tfvars with user inputs
fi

# Validate terraform.tfvars exists
if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
    die "terraform/terraform.tfvars not found. Run: ./deploy.sh --create-tfvars"
fi
```

---

## Phase 5: Documentation
**Status**: NOT STARTED

### File 1 (UPDATE): `README.md`
**Changes**:
1. Add "Quick Start" section at the top
2. Add link to `SETUP_GUIDE.md`
3. Update prerequisites to mention OIDC
4. Add troubleshooting section

### File 2 (NEW): `SETUP_GUIDE.md`
**Content**:
1. Prerequisites (AWS account, GitHub account, CLI tools)
2. GitHub OIDC setup (reference `OIDC_SETUP.md`)
3. AWS profile setup
4. Fork and configure the repo
5. Run deploy.sh

### File 3 (NEW): `OIDC_SETUP.md`
**Content**:
1. Explain GitHub OIDC (why it's better than credentials)
2. How Terraform creates the IAM role
3. How GitHub Actions assumes it
4. No manual IAM setup required
5. Troubleshooting OIDC issues

---

## Phase 6: Validation
**Status**: NOT STARTED

**Commands to run**:
```bash
# Check all files exist
ls -la .github/workflows/deploy.yml
ls -la terraform/{variables,main,outputs}.tf
ls -la terraform/terraform.tfvars.example
ls -la deploy.sh

# Validate syntax
terraform validate
terraform fmt -recursive
yamllint .github/workflows/deploy.yml  # If yamllint installed

# Verify no hardcoded values remain
grep -r "mrityunjay-genai" . --include="*.sh" --include="*.tf" --include="*.yml"
grep -r "386986622779" . --include="*.sh" --include="*.tf" --include="*.yml"

# Test script can read git repo
cd /tmp && git clone https://github.com/test/repo && cd repo
# Run deploy.sh logic to extract repo name
```

---

## Summary of New/Modified Files

| File | Type | Phase | Priority |
|------|------|-------|----------|
| `.github/workflows/deploy.yml` | Modify | 2 | CRITICAL |
| `terraform/variables.tf` | Modify | 3 | HIGH |
| `terraform/main.tf` | Verify | 3 | MEDIUM |
| `terraform/terraform.tfvars.example` | New | 3 | HIGH |
| `deploy.sh` | Modify | 4 | HIGH |
| `README.md` | Update | 5 | MEDIUM |
| `SETUP_GUIDE.md` | New | 5 | HIGH |
| `OIDC_SETUP.md` | New | 5 | MEDIUM |
| `project_troubleshoot/PHASE_1_ANALYSIS.md` | New | 1 | ✅ DONE |
| `project_troubleshoot/FILES_TO_MODIFY.md` | New | 1 | ✅ DONE |

---

## Rollback Plan

If any phase fails:
1. `git diff` shows changes made
2. `git checkout` reverts changes
3. `git log` shows previous working state
4. All changes are incremental and testable

---

**Phase 1 Status**: ✅ COMPLETE
**Ready to proceed to Phase 2**: Yes

Review the analysis in `PHASE_1_ANALYSIS.md` and approve to proceed with Phase 2.
