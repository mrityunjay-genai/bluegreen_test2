# Complete Debug Report: AWS Blue-Green Deployment

## Project Overview
AWS Blue-Green Deployment learning project with:
- Terraform provisioning infrastructure
- GitHub Actions CI/CD pipeline
- FastAPI application
- ECR, ECS Fargate, ALB, CodeDeploy

## Issues Found and Fixed

### ✅ ISSUE #1: GitHub OIDC Trust Policy Mismatch (FIXED)
**Error:** `Could not assume role with OIDC: Not authorized to perform sts:AssumeRoleWithWebIdentity`

**Root Cause:** GitHub organization migrated to immutable subject claims format with numeric IDs, but the Terraform trust policy only accepted the classic format.

**Actual Subject Claim:** `repo:mrityunjay-genai@206511308/bluegreen_test2@1507486891`
**Expected by Policy:** `repo:mrityunjay-genai/bluegreen_test2:*`

**Fix Applied:** Updated `terraform/main.tf` lines 465-475 to accept both formats:
```hcl
"token.actions.githubusercontent.com:sub" = [
  "repo:${var.github_repo}:*",
  "repo:${local.github_owner}@*/${local.github_repo_name}@*:*"
]
```

**Status:** ✅ Verified working - OIDC authentication now succeeds

---

### ✅ ISSUE #2: Terraform Missing in GitHub Actions (FIXED)
**Error:** `/home/runner/work/_temp/.../sh: line 2: terraform: command not found`

**Root Cause:** GitHub Actions runner doesn't have Terraform pre-installed, but workflow tried to run `terraform` commands.

**Fix Applied:** Add `hashicorp/setup-terraform@v3` action before configuration loading step in `.github/workflows/deploy.yml`

**Status:** ✅ Terraform now available in runner

---

### ✅ ISSUE #3: Terraform Backend Not Configured (FIXED)
**Error:** `Warning: No outputs found`

**Root Cause:** Workflow used `terraform init -backend=false` which prevented reading Terraform state, causing "No outputs found" warning and step failure.

**Fix Applied:** Changed approach in `.github/workflows/deploy.yml` to derive resource names deterministically instead of reading Terraform state:
1. Extract repository name from `${{ github.repository }}`
2. Apply same naming convention as Terraform uses (project_name from repo name)
3. Query AWS directly for unpredictable names (ALB DNS name)
4. No dependency on Terraform state files

**Status:** ✅ Configuration loading now works without state access

---

### ⏳ ISSUE #4: ECR Login Token Expiration (UNRESOLVED)
**Error:** `unknown: unexpected status from HEAD request to .../v2/bluegreen-test2/blobs/...: 403 Forbidden`

**Root Cause:** AWS OIDC session credentials or ECR login tokens expire between when they're obtained and when Docker push is executed.

**Multiple Attempted Fixes:**
1. ✗ Call `aws ecr get-login-password` right before push (token still expires)
2. ✗ Use separate `aws-actions/amazon-ecr-login@v2` step immediately before push (token expires between steps)
3. ✗ Build and push in same step with inline credential refresh (still times out)
4. ✗ Install Terraform only when needed (doesn't affect token lifetime)

**Current State:** Docker build completes successfully, ECR login credentials are obtained, but push fails with 403 Forbidden. The timing between login and push is still causing expiration.

**Potential Root Causes:**
- AWS OIDC session created by `configure-aws-credentials@v4` has very short expiration (maybe 15 mins)
- During Docker build (which takes ~1-2 minutes), the session might be expiring
- ECR credentials are temporary (12-hour default) but AWS session is shorter
- GitHub Actions runner environment might be delaying credential availability

**Next Steps to Try:**
1. Use S3 backend for Terraform state so GitHub Actions can read outputs directly
2. Build and push Docker image locally, before pushing code to GitHub
3. Use AWS credential refresh between build and push steps
4. Check AWS session token expiration time and validity period
5. Consider using native registry mirroring or Docker buildx features
6. Verify that AWS credentials environment variables are properly propagated

---

## Files Modified

1. **terraform/main.tf** (line 465-475)
   - Updated OIDC trust policy to accept both classic and immutable subject claim formats

2. **.github/workflows/deploy.yml** (multiple sections)
   - Removed early `hashicorp/setup-terraform` installation
   - Added Terraform setup right before configuration loading
   - Replaced `terraform output` commands with derived resource names
   - Simplified Docker build and push to single combined step
   - Moved ECR login inline with docker build/push

3. **scripts/validate-config.sh** - No changes needed (correctly validates the new approach)

---

## Deployment Progress

The deployment now successfully completes these steps:

✅ STEP 0: Tools and credentials validated
✅ STEP 1: Tests skipped (--skip-tests flag)
✅ STEP 1.5: Configuration validated
✅ STEP 2: ECR registry created
✅ STEP 3: Docker image built and pushed locally
✅ STEP 4: AWS infrastructure created (Terraform)
✅ STEP 5: GitHub OIDC role configured
✅ STEP 6: Code pushed to GitHub
✅ STEP 7: GitHub Actions pipeline started
✅ GitHub test stage: Tests passed
✅ GitHub build stage: Image built
⏳ GitHub push stage: **FAILS at ECR push (403 Forbidden)**

---

## Key Learnings

1. **GitHub OIDC Subject Claims:** Organizations migrating to immutable claims need trust policies that accept both formats
2. **Terraform Backend:** GitHub Actions workflows can't access local Terraform state; must either:
   - Use S3 backend for remote state
   - Derive resource names deterministically
   - Query AWS directly for resource properties
3. **AWS Credential Lifetime:** OIDC sessions created by GitHub Actions may have different expiration times than expected
4. **ECR Token Management:** Docker login tokens are short-lived; timing between obtaining and using them is critical

---

## Recommendations

1. **Short-term:** Investigate AWS session expiration during the build process
2. **Medium-term:** Configure S3 backend for Terraform state and AWS credential refresh
3. **Long-term:** Consider using container registry features like docker buildx with native integration

---

## Testing Checklist

- [x] OIDC authentication with GitHub Actions
- [x] Terraform provisioning in GitHub Actions
- [x] Configuration loading without state files
- [x] Docker image building locally
- [ ] Docker image push to ECR (blocked by 403 error)
- [ ] ECS deployment
- [ ] CodeDeploy blue-green swap
- [ ] Health checks and smoke tests
