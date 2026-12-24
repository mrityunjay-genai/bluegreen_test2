# Root Cause Analysis: GitHub OIDC Authentication Failure

## Failure Symptoms
- GitHub Actions pipeline fails with: `Could not assume role with OIDC: Not authorized to perform sts:AssumeRoleWithWebIdentity`
- Deploy script gets to Step 7 (Watching GitHub Actions) successfully
- CodeDeploy never gets triggered because the pipeline fails at the AWS login step

## Root Cause
GitHub has migrated the organization `mrityunjay-genai` to use **immutable subject claims** with numeric IDs.

### Actual Subject Claim (Immutable Format)
```
repo:mrityunjay-genai@206511308/bluegreen_test2@1507486891
```

### Expected Subject Claim (Classic Format)
```
repo:mrityunjay-genai/bluegreen_test2:*
```

### Current Trust Policy (terraform/main.tf line 467)
```hcl
"token.actions.githubusercontent.com:sub" = "repo:${var.github_repo}:*"
```

This expands to:
```
repo:mrityunjay-genai/bluegreen_test2:*
```

## The Mismatch
The trust policy uses `StringLike` with a wildcard, expecting the classic format with `:*` suffix, but GitHub is sending the immutable format with `@numeric_id` suffixes instead.

## Solution
Update the trust policy to accept **both** formats using multiple `StringLike` conditions:

1. Classic format: `repo:owner/repo:*`
2. Immutable format: `repo:owner@*/repo@*:*`

This allows the trust policy to work regardless of which format GitHub uses.

## Files to Modify
- `terraform/main.tf` (lines 465-470): Update the Condition for the trust policy

## Next Steps
1. Update the trust policy to accept both formats
2. Re-apply Terraform
3. Redeploy using `./deploy.sh --skip-tests`
