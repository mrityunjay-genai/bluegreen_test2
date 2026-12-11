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

The deployment script automatically sets these for you:

- `AWS_ACCESS_KEY_ID` - AWS credentials (used by GitHub Actions)
- `AWS_SECRET_ACCESS_KEY` - AWS credentials (used by GitHub Actions)
- `AWS_ROLE_ARN` - IAM role for CodeDeploy (optional for OIDC)

**To set manually (if needed):**
```bash
gh secret set AWS_ACCESS_KEY_ID --body "your-key-id" --repo your-org/bluegreen_test
gh secret set AWS_SECRET_ACCESS_KEY --body "your-secret" --repo your-org/bluegreen_test
```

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

## Workflow Customization

**Change AWS region:**
Edit `.github/workflows/deploy.yml` line 17:
```yaml
env:
  AWS_REGION: us-east-2  # Change to your region
```

**Change ECR repository name:**
Edit line 18:
```yaml
  ECR_REPOSITORY: bluegreen  # Change to your repo name
```

**Change ECS cluster/service names:**
Edit lines 19-20:
```yaml
  ECS_CLUSTER: bluegreen-cluster
  ECS_SERVICE: bluegreen-service
```

**Demo: Switch blue↔green colors:**
Edit line 30:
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
