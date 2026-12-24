# Second Issue Found: Missing Terraform in GitHub Actions

## Failure Symptoms
After fixing the OIDC issue, the pipeline progressed further but failed on:
```
/home/runner/work/_temp/06f2215d-a452-45b8-a0d1-5f434138ba24.sh: line 2: terraform: command not found
```

## Root Cause
The GitHub Actions workflow (`deploy.yml`) runs `terraform` commands in the "Load configuration from Terraform outputs" step (line 88), but Terraform is not installed in the GitHub Actions runner environment.

The step tries to run:
```bash
cd terraform
terraform init -backend=false
terraform output -raw ecr_repository_name
# etc.
```

## Solution
Add a step to install Terraform before running the terraform commands. This is done using the official `hashicorp/setup-terraform@v3` action.

## Changes Made
Added a new step in `.github/workflows/deploy.yml` after `actions/checkout@v4`:

```yaml
- name: Set up Terraform
  uses: hashicorp/setup-terraform@v3
  with:
    terraform_version: "1.9"
```

This installs Terraform version 1.9 in the GitHub Actions runner, allowing the pipeline to run terraform commands.

## Related Files
- `.github/workflows/deploy.yml` - GitHub Actions workflow

## Impact
- The pipeline can now run terraform output commands to read the infrastructure configuration
- Deployment can proceed to CodeDeploy phase
