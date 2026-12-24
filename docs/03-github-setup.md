# GitHub Setup

## Repository Creation

1. Create a new GitHub repository (personal or organization)
2. Clone it locally
3. Copy this project files into it
4. Push to GitHub

```bash
# After cloning your empty repo
git clone git@github-genai:your-org/bluegreen_test.git
cd bluegreen_test

# Copy this project's files here
# (terraform/, .github/workflows/, app/, requirements.txt, Dockerfile, deploy.sh, etc.)

# Commit and push
git add .
git commit -m "initial: blue-green deployment setup"
git push -u origin main
```

## GitHub Secrets Setup

**No manual setup needed!** The deployment script automatically handles this:

1. `./deploy.sh` runs `terraform apply`
2. Terraform creates an IAM role
3. `deploy.sh` sets `AWS_ROLE_ARN` secret automatically:
   ```bash
   gh secret set AWS_ROLE_ARN --body "arn:aws:iam::..."
   ```

**No AWS credentials are stored in GitHub:**
- ✅ No AWS_ACCESS_KEY_ID
- ✅ No AWS_SECRET_ACCESS_KEY
- ✅ Only an IAM role ARN (which is temporary)

**Why?** See [06-oidc-explained.md](06-oidc-explained.md) for security details.

## GitHub Actions Workflow

The deployment pipeline is defined in `.github/workflows/deploy.yml`

**Branches:**
- `dev` → Run tests only (no deployment)
- `test` → Deploy to green environment (port 9000)
- `main` → Deploy to blue environment (port 80, production)

**Pipeline stages:**
1. Test: Run pytest
2. Build: Build Docker image, push to ECR
3. Push: Push code to repository
4. Deploy: Trigger CodeDeploy
5. Verify: Health checks

## SSH Authentication (Dual Accounts)

If using multiple GitHub accounts, ensure your git remote uses the correct SSH alias:

```bash
# Check current remote
git remote -v

# If using genai account, it should show:
# origin  git@github-genai:your-org/bluegreen_test.git (fetch)

# If wrong, update it:
git remote set-url origin git@github-genai:your-org/bluegreen_test.git
```

The deploy script detects the SSH alias automatically:
- Extracts alias from remote URL using regex: `git@github-([a-z-]+):`
- Validates authentication before pushing
- Provides specific troubleshooting if auth fails

## Customization

**Do NOT edit `.github/workflows/deploy.yml` for configuration!**

All customization happens in ONE place: `terraform/terraform.tfvars`

```hcl
github_repo = "your-username/your-repo"
aws_region = "us-east-2"      # Change AWS region here
project_name = "my-app"       # Changes resource names
alert_email = "you@example.com"  # Receives alarms
```

See [07-configuration.md](07-configuration.md) for all options.

**Demo: Switch blue↔green colors:**
Still done by editing `.github/workflows/deploy.yml` line 30:
```yaml
APP_COLOR: blue  # Change to "green" to trigger a demo deployment
```

Commit, push, and watch the deployment happen with zero downtime!

## Verifying GitHub Setup

```bash
# Test SSH auth works
ssh -T git@github-genai  # or git@github-personal
# Expected: "Hi [username]! You've successfully authenticated..."

# Verify workflow file exists
ls -la .github/workflows/deploy.yml

# Check workflow syntax
gh workflow list
# Should show your deploy.yml workflow

# View workflow runs
gh run list

# Watch a specific run
gh run watch [run-id]
```

## GitHub CLI Commands

**Common commands you'll use:**

```bash
# View all workflow runs
gh run list

# Watch the most recent run in real-time
gh run watch

# View a specific run's details
gh run view [run-id]

# View failed step logs
gh run view [run-id] --log-failed

# Authenticate with GitHub
gh auth login
```

## Branch Protection (Optional)

For production safety, add branch protection to `main`:

1. Go to Repository → Settings → Branches
2. Add rule for branch `main`
3. Require status checks to pass before merging
4. Select `deploy` workflow

This ensures all GitHub Actions pass before code merges to production.

## Next Steps

- Run [02-quick-start.md](02-quick-start.md) to deploy
- Or read [04-aws-setup.md](04-aws-setup.md) for AWS details
