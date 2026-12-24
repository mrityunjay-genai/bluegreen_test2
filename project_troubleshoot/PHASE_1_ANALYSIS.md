# Phase 1: Troubleshooting Report & Analysis

**Date**: 2026-12-24  
**Status**: Analysis Complete - Ready for fixes  
**Goal**: Make this project reusable for any user, any GitHub repo, any AWS account

---

## Current Architecture

### Technology Stack
- **Application**: FastAPI (Python 3.12)
- **Containerization**: Docker
- **Registry**: AWS ECR (Elastic Container Registry)
- **Orchestration**: AWS ECS Fargate (serverless containers)
- **Load Balancing**: AWS ALB (Application Load Balancer)
- **Deployment Strategy**: AWS CodeDeploy (Blue-Green)
- **IaC**: Terraform
- **CI/CD**: GitHub Actions
- **Authentication**: Currently hardcoded AWS credentials (SHOULD be OIDC)

### Current Flow (What Works)
```
git push main
  ↓
GitHub Actions workflow triggers
  ↓
Step 1: Run pytest
Step 2: Log in to AWS (using hardcoded AWS_ACCESS_KEY_ID/SECRET)
Step 3: Build & push Docker image to ECR
Step 4: Create new ECS task definition
Step 5: Trigger CodeDeploy blue-green swap
Step 6: Smoke test the live endpoint
```

### deploy.sh Steps
```
Step 0: Preflight checks (tools, AWS profile, GitHub auth)
Step 1: Run tests locally
Step 2: Create ECR registry (terraform apply -target)
Step 3: Build & push Docker image
Step 4: Create all AWS infrastructure (terraform apply)
Step 5: Set GitHub secret AWS_ROLE_ARN (tries to use OIDC role that doesn't exist yet)
Step 6: Commit & push to main
Step 7: Watch GitHub Actions run
Step 8: Confirm CodeDeploy swap
Step 9: Smoke test
Step 10: Print links to resources
```

---

## Current Failures

### Critical Issue 1: Credentials vs OIDC Mismatch
- **deploy.sh Step 5** expects to set `AWS_ROLE_ARN` secret and use OIDC
- **GitHub Actions workflow** (line 87-88) uses `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` (hardcoded credentials)
- **Result**: Workflow never actually uses the OIDC role that deploy.sh tries to set up
- **Security Risk**: AWS credentials stored in GitHub Secrets never expire and can be compromised

### Critical Issue 2: Hardcoded GitHub Repository
Multiple files hardcode `mrityunjay-genai/bluegreen_test2`:
- `deploy.sh:39` - `GITHUB_REPO="mrityunjay-genai/bluegreen_test2"`
- `terraform/variables.tf:45` - `default = "mrityunjay-genai/bluegreen_test"`

**Problem**: New user forks repo → their fork is different → all scripts fail

### Critical Issue 3: Hardcoded AWS Account & Region
- `deploy.sh` hardcodes region in line 38: `REGION="us-east-2"`
- `terraform/variables.tf` has default region: `us-east-2`
- **Problem**: New user in different region has to edit multiple files

### Critical Issue 4: Hardcoded ECS/CodeDeploy Names
GitHub Actions workflow (lines 18-25) hardcodes:
```yaml
ECR_REPOSITORY: bluegreen
ECS_CLUSTER: bluegreen-cluster
ECS_SERVICE: bluegreen-service
TASK_FAMILY: bluegreen-task
CODEDEPLOY_APP: bluegreen-app
CODEDEPLOY_GROUP: bluegreen-dg
ALB_NAME: bluegreen-alb
```

These must match what Terraform creates. Currently they do, but:
- If `terraform/variables.tf` changes `project_name`, the workflow breaks
- New user can't use different naming scheme without editing the workflow
- No clear link between deploy.sh variables and workflow environment variables

### Critical Issue 5: Missing terraform.tfvars
- `terraform/terraform.tfvars` is NOT in git (correctly, it's user-specific)
- `terraform/variables.tf` has hardcoded defaults instead of REQUIRED values
- New user has no clear guidance on creating their own `terraform.tfvars`
- The `FILES_TO_CUSTOMIZE.md` explains it, but script doesn't enforce it

### Critical Issue 6: No Automatic Repository Detection
- `deploy.sh` requires hardcoding GitHub repo
- **Could be improved**: `git remote get-url origin` → extract owner/repo automatically

---

## Hardcoded Values Found

### Location 1: deploy.sh (Line 39)
```bash
GITHUB_REPO="mrityunjay-genai/bluegreen_test2"
```
**Used in**:
- Line 229: Set GitHub secret
- Line 309: Trigger workflow
- Line 319, 340: Watch run status
- Line 412: Print pipeline link

**Impact**: Every new user must edit this

---

### Location 2: terraform/variables.tf (Line 45)
```hcl
default = "mrityunjay-genai/bluegreen_test"
```
**Used in**:
- OIDC trust policy (expects this exact repo)
- When `terraform/terraform.tfvars` doesn't set `github_repo`

**Impact**: Terraform creates IAM role trusting WRONG repository

---

### Location 3: .github/workflows/deploy.yml (Lines 18-25)
```yaml
ECR_REPOSITORY: bluegreen
ECS_CLUSTER: bluegreen-cluster
ECS_SERVICE: bluegreen-service
TASK_FAMILY: bluegreen-task
CODEDEPLOY_APP: bluegreen-app
CODEDEPLOY_GROUP: bluegreen-dg
ALB_NAME: bluegreen-alb
```

**Used in**: Steps 2-6 of workflow (build, push, deploy)

**Impact**: Must match Terraform output. If changed, workflow fails.

---

### Location 4: deploy.sh (Line 38)
```bash
REGION="us-east-2"
```

**Used in**: Steps 2-10 (every AWS operation)

**Impact**: User in different region must edit script

---

### Location 5: GitHub Actions Auth (Lines 87-88)
```yaml
aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
```

**Problem**: Uses hardcoded credentials instead of OIDC

**Should be**:
```yaml
role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
aws-region: ${{ env.AWS_REGION }}
```

---

## Files That Will Be Modified

### Phase 2 (GitHub Actions OIDC)
- `.github/workflows/deploy.yml` - Replace credentials auth with OIDC, add dynamic variable support

### Phase 3 (Terraform Parameterization)
- `terraform/variables.tf` - Remove hardcoded defaults, add required variables for GitHub repo
- `terraform/main.tf` - Ensure all resource names use variables
- **NEW**: `terraform/terraform.tfvars.example` - Template for new users

### Phase 4 (deploy.sh Improvements)
- `deploy.sh` - Auto-detect GitHub repo, add `--create-tfvars` option, remove hardcoded region

### Phase 5 (Documentation)
- `README.md` - Add setup section
- **NEW**: `SETUP_GUIDE.md` - Step-by-step for new users
- **NEW**: `OIDC_SETUP.md` - GitHub OIDC configuration details

---

## Modified Files Summary

| File | Changes | Priority |
|------|---------|----------|
| `.github/workflows/deploy.yml` | OIDC auth, dynamic env vars | CRITICAL |
| `terraform/variables.tf` | Make github_repo required, add account ID | HIGH |
| `terraform/main.tf` | Use variables for all names | MEDIUM |
| `deploy.sh` | Auto-detect repo, --create-tfvars | HIGH |
| `terraform/terraform.tfvars.example` | Create template | HIGH |
| `README.md` | Add setup instructions | MEDIUM |
| `SETUP_GUIDE.md` | Create new user guide | HIGH |

---

## Validation Checkpoints

After Phase 2 (GitHub Actions):
```bash
# Workflow YAML must be valid
yamllint .github/workflows/deploy.yml

# No hardcoded AWS credentials in workflow
grep -c "AWS_ACCESS_KEY_ID" .github/workflows/deploy.yml  # Should be 0
grep -c "role-to-assume" .github/workflows/deploy.yml      # Should be > 0
```

After Phase 3 (Terraform):
```bash
terraform validate
terraform fmt -recursive
terraform plan -var="github_repo=testuser/testrepo"
```

After Phase 4 (deploy.sh):
```bash
# Script should auto-detect repo
./deploy.sh --preflight-only  # Should not require manual editing first
```

---

## Success Criteria

For the project to be truly reusable:

✓ New user can fork the repo
✓ New user edits only `terraform.tfvars` (2 values: github_repo, optionally region)
✓ New user runs `./deploy.sh --skip-tests`
✓ Script auto-detects current GitHub repo
✓ Script creates terraform.tfvars if missing
✓ No editing of deploy.sh needed
✓ No editing of .github/workflows/deploy.yml needed
✓ Terraform validation passes
✓ GitHub Actions workflow validates without errors
✓ Zero hardcoded values specific to user/account/repo

---

## Notes for Implementation

1. **OIDC Role ARN**: Will be output by Terraform → passed to GitHub via `deploy.sh`
2. **Dynamic Environment Variables**: Terraform outputs should populate GitHub env or use GitHub context
3. **Account ID**: Can be obtained from `aws sts get-caller-identity` in deploy.sh
4. **Region Detection**: Can be from `AWS_PROFILE` or CLI default or `terraform/terraform.tfvars`
5. **Repo Detection**: Use `git remote get-url origin` → extract owner/repo

---

**Next Step**: Phase 2 - Fix GitHub Actions to use OIDC authentication
