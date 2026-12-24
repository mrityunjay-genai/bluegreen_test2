# Phase 2: GitHub Actions OIDC Implementation - Detailed Analysis

**Date**: 2026-12-24  
**Goal**: Replace hardcoded AWS credentials with secure OIDC authentication  
**File to Modify**: `.github/workflows/deploy.yml`

---

## Current State Analysis

### Current AWS Authentication (Lines 84-89)
```yaml
- name: Log in to AWS
  uses: aws-actions/configure-aws-credentials@v4
  with:
    aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
    aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
    aws-region: ${{ env.AWS_REGION }}
```

**Problems**:
1. ❌ Uses hardcoded AWS credentials that must be manually created
2. ❌ Credentials stored in GitHub Secrets (readable by anyone with repo access)
3. ❌ Credentials never expire (security risk)
4. ❌ Each new repository needs manual secret setup
5. ❌ Rotations are painful and rarely done

---

## Current Permissions Block (Lines 32-33)
```yaml
permissions:
  contents: read
```

**Problems**:
1. ❌ Missing `id-token: write` (required for OIDC)
2. ✅ Has `contents: read` (correct, we need to checkout code)

---

## Current Environment Variables (Lines 16-30)
```yaml
env:
  AWS_REGION: us-east-2
  ECR_REPOSITORY: bluegreen
  ECS_CLUSTER: bluegreen-cluster
  ECS_SERVICE: bluegreen-service
  TASK_FAMILY: bluegreen-task
  CONTAINER_NAME: app
  CODEDEPLOY_APP: bluegreen-app
  CODEDEPLOY_GROUP: bluegreen-dg
  ALB_NAME: bluegreen-alb
  APP_COLOR: blue
```

**Problems**:
1. ❌ Hardcoded names (bluegreen, bluegreen-cluster, etc.)
2. ❌ Must match what Terraform creates
3. ❌ If new user changes `project_name` in Terraform, workflow breaks

---

## AWS API Calls That Need Credentials

Lines using `aws` CLI (all will work with OIDC-assumed role if role has permissions):

1. **Line 110-115**: `aws ecs describe-task-definition` - Read current task definition
2. **Line 145-147**: `aws elbv2 describe-load-balancers` - Find ALB DNS name
3. **Lines 101-103**: `docker push` to ECR (authenticated via `aws ecr get-login-password`)

**All of these will work with OIDC-assumed credentials**.

---

## Changes Required

### Change 1: Update Permissions Block (Lines 32-33)

**Current**:
```yaml
permissions:
  contents: read
```

**New**:
```yaml
permissions:
  contents: read
  id-token: write
```

**Why**: `id-token: write` allows GitHub to generate OIDC token to exchange with AWS

---

### Change 2: Replace AWS Credentials with OIDC (Lines 84-89)

**Current**:
```yaml
- name: Log in to AWS
  uses: aws-actions/configure-aws-credentials@v4
  with:
    aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
    aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
    aws-region: ${{ env.AWS_REGION }}
```

**New**:
```yaml
- name: Log in to AWS
  uses: aws-actions/configure-aws-credentials@v4
  with:
    role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
    aws-region: ${{ env.AWS_REGION }}
```

**Why**:
- `role-to-assume` - Terraform creates an IAM role; GitHub gets its ARN via `deploy.sh`
- No `aws-access-key-id` / `aws-secret-access-key` needed
- `aws-region` stays the same

---

### Change 3: Update Environment Variables to Be Less Hardcoded

**Current** (lines 16-25): All hardcoded values

**New**: Make them configurable but keep defaults

**Strategy**: 
1. Keep the `env:` block at top level (for simple deployments)
2. Add a comment explaining how to override for custom names
3. For Phase 3, we'll make these come from Terraform outputs via GitHub

**New env block**:
```yaml
env:
  # These match the Terraform variable "project_name"
  # To use different values, update Terraform and then set:
  # ECR_REPOSITORY: $(terraform output -raw ecr_repository_name)
  # ECS_CLUSTER: $(terraform output -raw ecs_cluster_name)
  # etc.
  AWS_REGION: us-east-2
  ECR_REPOSITORY: bluegreen
  ECS_CLUSTER: bluegreen-cluster
  ECS_SERVICE: bluegreen-service
  TASK_FAMILY: bluegreen-task
  CONTAINER_NAME: app
  CODEDEPLOY_APP: bluegreen-app
  CODEDEPLOY_GROUP: bluegreen-dg
  ALB_NAME: bluegreen-alb
  APP_COLOR: blue
```

**Note**: For Phase 2, we keep these as-is. Phase 3 will make them derive from Terraform outputs.

---

## What Terraform Must Create for OIDC to Work

Terraform will create (via `github_oidc_role` or similar IAM role):

1. **IAM Role** with:
   - Trust policy allowing `github.com/[GITHUB_REPO]` to assume it
   - Permissions for: ECS, ECR, CodeDeploy, ALB, CloudWatch logs
   - Trust only the specific repository (not all GitHub)

2. **Role ARN** output: `arn:aws:iam::ACCOUNT:role/github-oidc-role`

3. **deploy.sh** will read this ARN and set it as GitHub secret

**Flow**:
```
Terraform creates IAM role + trust policy
↓
deploy.sh reads role ARN: $(terraform output github_actions_role_arn)
↓
deploy.sh sets GitHub secret: gh secret set AWS_ROLE_ARN --body "$ROLE_ARN"
↓
GitHub Actions reads from ${{ secrets.AWS_ROLE_ARN }}
↓
GitHub exchanges OIDC token with AWS for temporary credentials (1 hour)
↓
AWS CLI uses temporary credentials
↓
Deployment succeeds
```

---

## Validation Checks After Phase 2

### Check 1: Workflow YAML is Valid
```bash
yamllint .github/workflows/deploy.yml
# Should have no errors
```

### Check 2: No Hardcoded Credentials Remain
```bash
grep -n "AWS_ACCESS_KEY_ID\|AWS_SECRET_ACCESS_KEY" .github/workflows/deploy.yml
# Should find 0 results
```

### Check 3: OIDC Configuration Present
```bash
grep -n "role-to-assume\|id-token" .github/workflows/deploy.yml
# Should find both
```

### Check 4: Permissions Include id-token
```bash
grep -A5 "^permissions:" .github/workflows/deploy.yml
# Should show:
#   contents: read
#   id-token: write
```

---

## Why This Works with Any Repository

**Before (hardcoded credentials)**:
- Same credentials work for any repo
- But each repo needs them manually set up
- Multiple repos = multiple copies of keys = bigger breach surface

**After (OIDC)**:
- Terraform creates a role **per repository**
- Trust policy is `repo:OWNER/REPO:*` - only this repo can use it
- Each repository gets its own role ARN
- Role is specific to that account
- No keys to manage or rotate

**Example for new user**:
1. User forks repo
2. User runs `terraform apply` in their account
3. Terraform outputs `github_actions_role_arn`
4. User runs `./deploy.sh`
5. deploy.sh sets `AWS_ROLE_ARN` secret to that ARN
6. GitHub Actions automatically assumes that role
7. Done - no manual secret management

---

## Security Improvement

| Aspect | Before | After |
|--------|--------|-------|
| Credentials storage | GitHub Secrets | OIDC token (temporary) |
| Credentials lifetime | Never expire | 1 hour |
| Rotation frequency | Never (manual) | Automatic per workflow |
| Access scope | All AWS services repo owner has | Only what IAM role allows |
| Breach impact | Account compromise | Nothing (token is gone in 1 hour) |
| Setup per new repo | Manual secret creation | Automatic via deploy.sh |

---

## Edge Cases Handled

### Edge Case 1: Workflow on PR from Fork
- PR from fork won't have `AWS_ROLE_ARN` secret
- Workflow will skip AWS steps (they need the secret)
- Actually, with OIDC, we don't need the secret in the fork
- The role trusts the main repo, not the fork
- **Resolution**: OIDC validates the `github.repository` context

### Edge Case 2: Multiple GitHub Repositories
- Each repo gets its own IAM role
- Each role only trusts its specific repo
- Cannot cross-contaminate

### Edge Case 3: Different AWS Accounts
- Each Terraform deployment creates its own role
- Roles are in that specific account
- No sharing between accounts

---

## GitHub Actions Security Best Practices Implemented

✅ Using OIDC instead of long-lived credentials  
✅ Short-lived tokens (1 hour) instead of permanent secrets  
✅ Repository-specific role trust  
✅ Principle of least privilege (role only has needed permissions)  
✅ Audit trail (can see who/what assumed role in CloudTrail)  

---

## Implementation Checklist

- [ ] Update permissions block to include `id-token: write`
- [ ] Replace AWS credentials with OIDC role assumption
- [ ] Keep AWS_REGION env var (will be parameterized in Phase 3)
- [ ] Keep all other environment variables (will be refined in Phase 3)
- [ ] Validate YAML syntax
- [ ] Verify no hardcoded credentials remain
- [ ] Document the change in a commit

---

## Rollback Plan

If Phase 2 breaks something:
```bash
git diff .github/workflows/deploy.yml  # See exact changes
git checkout .github/workflows/deploy.yml  # Revert to credentials version
# Back to working state (if credentials secrets still exist)
```

However, after Phase 3+4, rollback becomes harder because Terraform will create the role and deploy.sh will expect it.

---

**Next Step**: Implement the changes (3 modifications to `.github/workflows/deploy.yml`)

**Estimated Time**: 10 minutes to modify, test validation commands
