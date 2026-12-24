# Setup Guide: Deploy Your First Blue-Green Application

**Time**: 20 minutes  
**Difficulty**: Beginner  
**Goal**: Get a live, monitored blue-green deployment running on AWS

---

## 1. What does this project do?

This project deploys a web application to AWS with **zero downtime**.

- You push code to GitHub
- Automated pipeline tests it, builds it, deploys it
- New version runs alongside old version (blue and green)
- Load balancer automatically switches traffic when new version is healthy
- If new version breaks, it rolls back automatically
- **Users never see downtime or errors**

---

## 2. What do I need?

### On your machine:
- Python 3.12 (`python --version`)
- Docker Desktop running (`docker info`)
- Git (`git --version`)
- AWS CLI v2 (`aws --version`)
- Terraform (`terraform version`)
- GitHub CLI (`gh --version`)

**Check all of them:**
```bash
python --version && docker info && git --version && aws --version && terraform version && gh --version
```

**Missing something?** See [01-prerequisites.md](01-prerequisites.md)

### Accounts:
- GitHub account (free tier OK)
- AWS account (free tier OK for small projects)

---

## 3. The only file you configure

**You edit exactly ONE file**: `terraform/terraform.tfvars`

That's it. No other configuration needed.

```hcl
# terraform/terraform.tfvars
github_repo = "your-username/bluegreen_deployment"
aws_region = "us-east-2"  # Optional
```

**You do NOT edit:**
- ✗ deploy.sh
- ✗ Terraform files
- ✗ GitHub Actions workflows
- ✗ App code
- ✗ Anything else

---

## 4. Step-by-step deployment

### Step 1: Fork and Clone (2 minutes)

**1a. Fork on GitHub**
- Go to: https://github.com/mrityunjay-genai/bluegreen_test2
- Click "Fork" (top right)
- You now have your own copy

**1b. Clone to your machine**
```bash
git clone https://github.com/YOUR-USERNAME/bluegreen_deployment
cd bluegreen_deployment
```

### Step 2: Set up AWS Profile (2 minutes)

**2a. Create AWS profile**
```bash
aws configure --profile bluegreen
```

You'll be prompted for:
- AWS Access Key ID → Get from AWS Console
- AWS Secret Access Key → Get from AWS Console
- Region → us-east-2 (or your preferred region)
- Output format → json

**New to AWS?** See [04-aws-setup.md](04-aws-setup.md)

### Step 3: Set up GitHub Login (1 minute)

**3a. Log in to GitHub CLI**
```bash
gh auth login
```

Follow the prompts. You need read/write access to your repository.

### Step 4: Create Configuration (3 minutes)

**Choose Option A or B:**

#### **Option A: Interactive (Recommended)**
```bash
./deploy.sh --create-tfvars
```

The script will:
- Auto-detect your GitHub repo (from git remote)
- Ask for AWS region (default: us-east-2)
- Create `terraform/terraform.tfvars`

**Example output:**
```
Creating terraform/terraform.tfvars interactively
GitHub repo [alice/bluegreen_deployment]: <press enter>
AWS region [us-east-2]: <press enter>
✓ Created terraform/terraform.tfvars
Next step: ./deploy.sh --skip-tests
```

#### **Option B: Manual Edit**
```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
vim terraform/terraform.tfvars
```

Edit one line:
```hcl
github_repo = "alice/bluegreen_deployment"
```

Then save and exit.

### Step 5: Deploy (12 minutes)

```bash
./deploy.sh --skip-tests
```

**What it does:**
1. ✓ Validates your setup
2. ✓ Creates ECR registry (for Docker images)
3. ✓ Builds and pushes Docker image
4. ✓ Creates AWS infrastructure (ALB, ECS, etc.)
5. ✓ Sets up GitHub OIDC (no credentials stored)
6. ✓ Pushes your code to GitHub
7. ✓ Watches GitHub Actions pipeline
8. ✓ Watches CodeDeploy blue-green swap
9. ✓ Smoke-tests the live site
10. ✓ Prints all the links

**Expected output at the end:**
```
THE APP
  page ................ http://...elb.amazonaws.com
  health .............. http://...elb.amazonaws.com/health
  metrics ............. http://...elb.amazonaws.com/metrics

MONITORING
  dashboard ........... https://...console.aws.amazon.com/cloudwatch...
  logs ................ https://...console.aws.amazon.com/logs...
  
THE PIPELINE
  this run ............ https://github.com/alice/bluegreen_deployment/actions/runs/...
```

### Step 6: Verify It Works (2 minutes)

**6a. Visit the app**
```bash
# Copy the app link from the output above and open it in your browser
# You should see a page that says "BLUE" or "GREEN"
```

**6b. Watch GitHub Actions**
```bash
# Go to: https://github.com/YOUR-USERNAME/bluegreen_deployment/actions
# You should see the workflow run with green checkmarks (✓)
```

**6c. Check CloudWatch logs**
```bash
# AWS Console → CloudWatch → Log Groups
# Find: /ecs/bluegreen (or /ecs/your-project-name)
# You should see logs from your running app
```

---

## 5. What to do next

### Make a change and redeploy
```bash
# 1. Edit the app (or just any file)
git add .
git commit -m "My first change"
git push

# 2. GitHub Actions runs automatically
# 3. App redeploys with zero downtime
# 4. Visit your app - it's the new version
```

### See it swap in real time
1. Open the app URL in one window
2. Run: `./deploy.sh --skip-tests`
3. Watch the page change color in real time
4. No downtime, no errors

### Delete everything when done
```bash
./deploy.sh --destroy
# Type "DELETE" to confirm
```

---

## 6. Troubleshooting

### "terraform/terraform.tfvars not found"
```bash
./deploy.sh --create-tfvars
```

### "github_repo invalid format"
Make sure `terraform/terraform.tfvars` has:
```hcl
github_repo = "owner/repo"  # NOT just the repo name
```

### "OIDC role does not trust this repository"
Verify your `terraform/terraform.tfvars` github_repo matches your actual GitHub repo:
```bash
git remote -v  # Shows your actual GitHub repo
```

### Script times out or gets stuck
This is normal the first time (Terraform is creating infrastructure). Wait 15+ minutes.

If it stays stuck:
1. Check the GitHub Actions logs: https://github.com/YOUR-USERNAME/bluegreen_deployment/actions
2. See [08-troubleshooting.md](08-troubleshooting.md)

---

## 7. Next Steps

### Learn how it works
- [00-project-overview.md](00-project-overview.md) — Architecture and components
- [FLOW.md](../FLOW.md) — End-to-end deployment flow (great for teaching)
- [06-oidc-explained.md](06-oidc-explained.md) — Why we don't store AWS keys

### Customize for your needs
- [07-configuration.md](07-configuration.md) — All configuration options
- Monitoring setup: See [MONITORING.md](../MONITORING.md)

### Deploy your own app
- Replace the FastAPI app in `app/` with your own
- Run the same `./deploy.sh --skip-tests` command
- It just works

---

## Key Takeaway

✅ **You only configure one file: `terraform/terraform.tfvars`**

Everything else is automatic:
- deploy.sh orchestrates the deployment
- Terraform creates AWS infrastructure
- GitHub Actions runs the pipeline
- CodeDeploy handles the blue-green swap

No manual AWS setup. No credentials in GitHub. No code editing.

Just one configuration file, and you have a production-ready, monitored, zero-downtime deployment.

---

**Questions?** See [08-troubleshooting.md](08-troubleshooting.md) or [06-oidc-explained.md](06-oidc-explained.md)
