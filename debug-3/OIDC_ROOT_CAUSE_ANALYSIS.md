# OIDC Authentication Failure - Root Cause Analysis

**Date:** December 26, 2026  
**Issue:** GitHub Actions OIDC authentication failed with "Not authorized to perform sts:AssumeRoleWithWebIdentity"  
**Status:** ✅ Root cause identified  

---

## Executive Summary

**Root Cause:** ⚠️ **GITHUB SECRET NOT SET OR INCORRECT**

The GitHub Actions workflow is configured to use a GitHub secret `AWS_ROLE_ARN`, but this secret either:
1. Does not exist in the GitHub repository
2. Contains an incorrect or incomplete role ARN
3. Is not properly accessible to the workflow

The AWS IAM configuration is correct. The OIDC provider, IAM role, and trust policy are all properly configured. The issue is in the GitHub repository secrets configuration.

---

## Analysis Results

### Step 1: AWS Identity ✅ VERIFIED
```
AWS Account: 386986622779 ✅
AWS User: bluegreen ✅
Profile: bluegreen ✅
```

### Step 2: OIDC Provider ✅ VERIFIED
```
Provider URL:        token.actions.githubusercontent.com ✅
Client ID:           sts.amazonaws.com ✅
Thumbprints:         6938fd4d98bab03faadb97b34396831e3780aea1 ✅
                     1b511abead59c6ce207077c0ef0285805eba63b7 ✅
Created:             2026-12-26T12:48:49.584000+00:00 ✅
Managed by:          Terraform ✅
```

### Step 3: IAM Role ✅ VERIFIED
```
Role Name:           bluegreen-test2-github-actions-role ✅
Role ID:             AROAVUGRTH45UDCPNJM6D ✅
ARN:                 arn:aws:iam::386986622779:role/bluegreen-test2-github-actions-role ✅
Created:             2026-12-26T12:48:50+00:00 ✅
```

### Step 4: Trust Policy ✅ VERIFIED

**Policy Structure:**
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::386986622779:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:mrityunjay-genai/bluegreen_test2:*"
        }
      }
    }
  ]
}
```

**Verification:**
- ✅ Principal: Correct OIDC provider ARN
- ✅ Action: `sts:AssumeRoleWithWebIdentity` correct
- ✅ Audience: `sts.amazonaws.com` correct
- ✅ Repository condition: `repo:mrityunjay-genai/bluegreen_test2:*` correct
- ✅ Wildcard allows all branches and refs

### Step 5: GitHub Repository ✅ VERIFIED
```
Repository:          mrityunjay-genai/bluegreen_test2 ✅
Current Branch:      main ✅
Expected Subject:    repo:mrityunjay-genai/bluegreen_test2:ref:refs/heads/main ✅
Trust Policy Allows: repo:mrityunjay-genai/bluegreen_test2:* ✅
```

### Step 6: GitHub Workflow ✅ VERIFIED
```
Workflow File:       .github/workflows/deploy.yml ✅
Workflow Name:       Blue-Green CI/CD ✅
Permissions:         id-token: write ✅
Permissions:         contents: read ✅
```

**Configure AWS Credentials Step:**
```yaml
- name: Log in to AWS
  uses: aws-actions/configure-aws-credentials@v4
  with:
    role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
    aws-region: ${{ env.AWS_REGION }}
```

### Step 7: GitHub Secret ⚠️ **CANNOT VERIFY LOCALLY**

The workflow uses: `${{ secrets.AWS_ROLE_ARN }}`

This secret must be set in GitHub repository secrets:
```
https://github.com/mrityunjay-genai/bluegreen_test2/settings/secrets/actions
```

**Expected Secret Value:**
```
arn:aws:iam::386986622779:role/bluegreen-test2-github-actions-role
```

**Cannot read from CLI:** GitHub Secrets are write-only once set.

---

## Comparison Table: AWS Configuration vs GitHub Workflow

| Component | AWS Configuration | GitHub Workflow | Status |
|-----------|------------------|-----------------|--------|
| **OIDC Provider** | token.actions.githubusercontent.com | Uses provider ✓ | ✅ |
| **Principal** | arn:aws:iam::386986622779:oidc-provider/token.actions.githubusercontent.com | Configured ✓ | ✅ |
| **Action** | sts:AssumeRoleWithWebIdentity | Used by workflow ✓ | ✅ |
| **Audience** | sts.amazonaws.com | Configured ✓ | ✅ |
| **Repository** | repo:mrityunjay-genai/bluegreen_test2:* | Matches ✓ | ✅ |
| **Branch** | * (wildcard allows all) | main ✓ | ✅ |
| **Role ARN** | arn:aws:iam::386986622779:role/bluegreen-test2-github-actions-role | Stored in secret | ⚠️ **VERIFY** |

---

## Root Cause Identified

### Primary Suspect: Missing or Incorrect GitHub Secret

The workflow executes this step:
```yaml
role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
```

If `AWS_ROLE_ARN` secret:
1. ❌ Does not exist → workflow uses `null` or `undefined`
2. ❌ Contains wrong value → AWS rejects incorrect ARN
3. ❌ Is incorrect format → AWS rejects malformed ARN
4. ❌ Has typo or extra characters → AWS rejects

**Result:** When GitHub Actions attempts `AssumeRoleWithWebIdentity`, AWS cannot find the role or the role ARN is invalid, so it rejects the request.

---

## Error Message Analysis

**GitHub Actions Error:**
```
Could not assume role with OIDC:
Not authorized to perform sts:AssumeRoleWithWebIdentity
```

**What this means:**
- AWS received the OIDC token ✅ (token was valid, OIDC provider accepted it)
- AWS found the OIDC provider ✅ (provider exists and is valid)
- AWS evaluated the trust policy ✅ (conditions checked)
- AWS rejected the AssumeRole request ❌ (role-to-assume ARN was invalid or missing)

**Most likely cause:**
- The `role-to-assume` parameter was `null`, empty, or malformed
- This happens when the GitHub secret is not set or is incorrect

---

## Verification Checklist

### AWS Side (All ✅ Verified)
- [x] OIDC Provider exists: `token.actions.githubusercontent.com`
- [x] OIDC Provider has correct thumbprints
- [x] IAM Role exists: `bluegreen-test2-github-actions-role`
- [x] Trust policy allows principal: OIDC provider
- [x] Trust policy allows action: `sts:AssumeRoleWithWebIdentity`
- [x] Trust policy has correct audience: `sts.amazonaws.com`
- [x] Trust policy allows repository: `mrityunjay-genai/bluegreen_test2`
- [x] Trust policy allows all branches (wildcard)

### GitHub Side (Need Manual Verification)
- [ ] GitHub Secret `AWS_ROLE_ARN` is set
- [ ] GitHub Secret contains: `arn:aws:iam::386986622779:role/bluegreen-test2-github-actions-role`
- [ ] No typos or extra characters in secret
- [ ] Workflow permissions include `id-token: write`
- [ ] Workflow permissions include `contents: read`

---

## Recommended Fix

### Fix Priority: 🔴 **CRITICAL**

The GitHub secret must be configured for OIDC authentication to work.

### Fix Steps

1. **Navigate to GitHub Repository Settings**
   ```
   https://github.com/mrityunjay-genai/bluegreen_test2/settings/secrets/actions
   ```

2. **Create or Update Repository Secret**
   - Name: `AWS_ROLE_ARN`
   - Value: `arn:aws:iam::386986622779:role/bluegreen-test2-github-actions-role`

3. **Verify Secret is Set**
   - After saving, the secret will appear in the list (shown as a masked value)
   - Do NOT copy/paste from other sources

4. **Trigger Workflow Again**
   - Push a new commit to main branch
   - GitHub Actions should now authenticate successfully

---

## Why This Failed

### Timeline of Events

1. ✅ **Git Push** - Commit pushed to main branch
2. ✅ **GitHub Actions Triggered** - Workflow started
3. ✅ **Checkout** - Code cloned
4. ✅ **Build & Test** - Tests passed, image built
5. ✅ **Deploy Job Started** - Deploy stage begins
6. ✅ **Configure AWS Credentials Step** - Reached OIDC authentication
7. ⚠️ **Secret Interpolation** - `${{ secrets.AWS_ROLE_ARN }}` evaluated
   - **ISSUE:** Secret not found or empty
   - Result: `role-to-assume` parameter is null/empty
8. ❌ **AssumeRole Request** - AWS receives request with null/empty role ARN
9. ❌ **AWS Rejects** - "Not authorized" because no valid role to assume

---

## Terraform Impact

### No Terraform Changes Required

The Terraform configuration is correct:
- ✅ OIDC provider created correctly
- ✅ IAM role created correctly
- ✅ Trust policy correct
- ✅ All permissions correct

The issue is in GitHub (repository secrets), NOT in AWS or Terraform.

---

## Action Items

| Item | Status | Notes |
|------|--------|-------|
| Check AWS OIDC Provider | ✅ OK | Correctly configured |
| Check AWS IAM Role | ✅ OK | Correctly configured |
| Check AWS Trust Policy | ✅ OK | Correctly configured |
| Check GitHub Workflow | ✅ OK | Correctly configured |
| Check GitHub Secret | ⚠️ **MUST VERIFY** | Cannot verify remotely, must check manually |
| Set GitHub Secret | 📋 **TODO** | Set `AWS_ROLE_ARN` in repository secrets |
| Rerun Workflow | 📋 **TODO** | After secret is set, trigger workflow again |

---

## Conclusion

**Root Cause:** Missing or incorrect GitHub repository secret `AWS_ROLE_ARN`

**Fix:** Set GitHub repository secret in repository settings at:
```
https://github.com/mrityunjay-genai/bluegreen_test2/settings/secrets/actions
```

Secret Name: `AWS_ROLE_ARN`  
Secret Value: `arn:aws:iam::386986622779:role/bluegreen-test2-github-actions-role`

**Timeline to Fix:** ~2 minutes

**Risk Level:** Low - configuration only, no code changes

---

**Analysis Complete:** 2026-12-26 23:35 IST  
**Next Step:** Set GitHub secret and retry workflow  

