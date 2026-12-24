# Quick Start: Deploy in 30 Minutes

**Assumptions:** You've completed [01-prerequisites.md](01-prerequisites.md)

**New user?** Start with [05-setup-guide.md](05-setup-guide.md) instead (it explains what's happening at each step).

---

## The One Command

```bash
export AWS_PROFILE=bluegreen
./deploy.sh --skip-tests
```

That's it. Everything else happens automatically.

**But first:** You need to configure one file: `terraform/terraform.tfvars`

---

## Step 1: Clone Repository

```bash
git clone https://github.com/your-username/bluegreen_deployment
cd bluegreen_deployment
```

## Step 2: Create Configuration

You ONLY edit this file: `terraform/terraform.tfvars`

**Option A: Interactive**
```bash
./deploy.sh --create-tfvars
# Script auto-detects your GitHub repo and creates the file
```

**Option B: Manual**
```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
vim terraform/terraform.tfvars
# Edit: github_repo = "your-username/bluegreen_deployment"
```

See [07-configuration.md](07-configuration.md) for all configuration options.

## Step 3: Deploy to AWS

```bash
export AWS_PROFILE=bluegreen
./deploy.sh --skip-tests
```

**What it does (automated):**
- ✓ Creates ECR registry
- ✓ Builds and pushes Docker image
- ✓ Creates all AWS infrastructure
- ✓ Sets up GitHub OIDC (no credentials stored)
- ✓ Pushes your code
- ✓ Deploys via GitHub Actions
- ✓ Performs blue-green swap
- ✓ Verifies with health checks
- ✓ Prints all the links

**Total time:** ~15 minutes first time, ~5 minutes after

**Troubleshooting during deployment:**

If you get an error, check [08-troubleshooting.md](08-troubleshooting.md)

## Step 4: Verify Deployment Success

The script will print something like:

```
THE APP
  page ................ http://bluegreen-alb-xxxxx.us-east-2.elb.amazonaws.com
  health .............. http://bluegreen-alb-xxxxx.us-east-2.elb.amazonaws.com/health
  metrics ............. http://bluegreen-alb-xxxxx.us-east-2.elb.amazonaws.com/metrics
```

**Verify the app is live:**
```bash
# Check health endpoint (should return 200)
curl http://bluegreen-alb-xxxxx.us-east-2.elb.amazonaws.com/health

# Check metrics
curl http://bluegreen-alb-xxxxx.us-east-2.elb.amazonaws.com/metrics

# View in browser
open http://bluegreen-alb-xxxxx.us-east-2.elb.amazonaws.com
```

## Step 5: Verify GitHub Actions Pipeline

```bash
# Watch the GitHub Actions run in real-time
gh run watch

# Or open in browser
open https://github.com/your-username/bluegreen_test/actions
```

## Step 6: Monitor the Deployment

```bash
# View CloudWatch logs
aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen

# View CloudWatch metrics in browser
# https://us-east-2.console.aws.amazon.com/cloudwatch/home?region=us-east-2#dashboards:name=bluegreen-overview
```

## Demo: Zero-Downtime Deployment

Now that your app is deployed, see the blue-green switching in action:

1. **Edit the app color** in `.github/workflows/deploy.yml` line 30:
   ```yaml
   APP_COLOR: green  # Change from "blue" to "green"
   ```

2. **Commit and push:**
   ```bash
   git add .github/workflows/deploy.yml
   git commit -m "demo: switch to green environment"
   git push
   ```

3. **Watch the magic:**
   ```bash
   # Monitor logs in real-time
   aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen
   
   # In another terminal, monitor the health endpoint
   watch -n 1 'curl http://bluegreen-alb-xxxxx.us-east-2.elb.amazonaws.com/api/info'
   
   # Watch GitHub Actions
   gh run watch
   ```

4. **Observe:**
   - No downtime (endpoint keeps responding)
   - Live version shows "color":"green" (instead of "blue")
   - CodeDeploy performs the switch automatically
   - If health checks fail, automatic rollback happens

## Step 7: When You're Done

Delete all AWS resources to stop paying:

```bash
# This costs $0.05/hour while running
export AWS_PROFILE=bluegreen
./deploy.sh --destroy

# Total time: ~5 minutes
# Frees up resources and saves $32-41/month
```

## Verification Checklist

- ✅ Prerequisites installed and verified
- ✅ AWS profile configured (`aws sts get-caller-identity --profile bluegreen`)
- ✅ GitHub SSH auth working (`ssh -T git@github-genai` or `git@github-personal`)
- ✅ Docker Desktop running
- ✅ Tests pass locally (`pytest -v`)
- ✅ Deployment completes (`./deploy.sh --skip-tests`)
- ✅ App is live and responding
- ✅ GitHub Actions pipeline succeeded
- ✅ CloudWatch logs showing traffic
- ✅ Demo: color change with zero downtime

## Next Steps

- **Want to understand the architecture?** Read [00-project-overview.md](00-project-overview.md)
- **Need detailed AWS setup?** Read [04-aws-setup.md](04-aws-setup.md)
- **Want to customize the deployment?** Read [05-terraform-customization.md](05-terraform-customization.md)
- **Experiencing issues?** Read [08-troubleshooting.md](08-troubleshooting.md)
- **Want to monitor in detail?** Read [07-monitoring.md](07-monitoring.md)
