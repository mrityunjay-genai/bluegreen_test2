# Third Issue Found: Terraform Backend Not Configured for GitHub Actions

## Failure Symptoms
After fixing the OIDC and Terraform installation issues, the pipeline progressed further but failed with:
```
##[error]Unable to process file command 'output' successfully.
##[error]Invalid format '^[[33m│^[[0m ^[[0m^[[1m^[[33mWarning: ^[[0m^[[0m^[[1mNo outputs found^[[0m'
```

## Root Cause
The workflow was running `terraform init -backend=false` which skips loading the Terraform backend configuration. This prevents Terraform from accessing the state file and therefore can't read any outputs.

The original workflow tried to use `terraform output` commands to read infrastructure resource names, but:
1. The Terraform backend was not configured (no S3 or other remote backend)
2. GitHub Actions runner has no access to local state files
3. Using `-backend=false` explicitly disabled backend access

## Why This Happened
The project was designed to work locally with no remote backend. When run in GitHub Actions, there's no way to access the Terraform state.

## Solution
Instead of trying to read Terraform state, derive the resource names from configuration values:
1. Use GitHub Actions context variables (`github.repository`)
2. Apply the same naming logic as Terraform uses (project_name from repo name)
3. Query AWS directly for resources that have unpredictable names (like ALB DNS name)

This approach:
- Works without Terraform backend configuration
- Doesn't depend on state files
- Remains deterministic (same inputs produce same resource names)
- Queries AWS for resource properties that have unique IDs

## Changes Made
Updated `.github/workflows/deploy.yml` "Load configuration from Terraform outputs" step to:
1. Derive PROJECT_NAME from repository name
2. Construct resource names using Terraform's naming convention
3. Query AWS directly for unpredictable names (ALB names)
4. No longer depends on `terraform output` or state files

## Related Files
- `.github/workflows/deploy.yml` - GitHub Actions workflow
- `terraform/main.tf` - Resource naming convention (locals)
- `terraform/variables.tf` - Variable defaults

## Impact
- Pipeline can now run without access to Terraform state
- No need for S3 backend configuration
- More self-contained and portable workflow
- Still produces consistent, verifiable deployments
