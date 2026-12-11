# Quick Start: Deploy in 30 Minutes

**Assumptions:** You've completed [01-prerequisites.md](01-prerequisites.md)

## Step 1: Clone and Enter the Repository

```bash
git clone git@github-genai:your-username/bluegreen_test.git
cd bluegreen_test

# Or if you're using a personal account:
git clone git@github-personal:your-username/bluegreen_test.git
cd bluegreen_test
```

## Step 2: Verify Everything Works Locally

```bash
# Run tests
pytest -v

# Build Docker image locally
docker build -t bluegreen:test .

# Start the app locally (optional, for testing)
docker run -p 8000:8000 bluegreen:test
# Visit http://localhost:8000/health

# Stop it
ctrl+c
```

## Step 3: Deploy to AWS

```bash
# Set the AWS profile
export AWS_PROFILE=bluegreen

# Run the deployment
./deploy.sh --skip-tests

# Total time: ~12-15 minutes
# This will:
# - Create ECR registry
# - Build and push Docker image
# - Create all 36 AWS resources
# - Deploy via GitHub Actions
# - Verify with health checks
# - Print all the links you need
```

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
