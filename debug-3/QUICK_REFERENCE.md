# Quick Reference: Blue-Green Deployment System

## One-Sentence Summary
**FastAPI app that deploys itself to AWS with zero downtime using blue-green traffic switching and automatic rollback on health check failure.**

---

## The 5-Step Deployment Process

```
1. Developer:  Commits code to main branch
                        ↓
2. GitHub:     Tests the code (pytest)
                        ↓
3. GitHub:     Builds Docker image & pushes to ECR
                        ↓
4. GitHub:     Registers new ECS task definition
                        ↓
5. CodeDeploy: Runs BOTH versions in parallel
              Checks health on :9000 (green/test)
              If healthy: Flips :80 (prod) to new version
              If unhealthy: Keeps old version, auto-rollback
              ↓
              ZERO DOWNTIME ACHIEVED ✓
```

---

## The Core Blue-Green Trick

```
PORT 80 (PRODUCTION) ──┐
                      ▼
                   ALB Listener
                      │
              ┌────────┴────────┐
              ▼                 ▼
           BLUE TG           GREEN TG
        (Current live)    (Being tested)
           Version A           Version B
         (1-2 tasks)        (1-2 tasks)
           RUNNING            RUNNING
           REAL USERS         TEST ONLY
                             (:9000)

HEALTH CHECK PASS ON :9000?
                      ▼
           YES: Flip the switch
           PORT 80 ──► GREEN TG (NEW VERSION)
           
           NO: Automatic rollback
           PORT 80 ──► BLUE TG (OLD VERSION)
           
Deregistration delay = 10 seconds
(Users stay connected to old version while it drains)
```

---

## Critical Concepts Explained Simply

### 1. What is Blue-Green Deployment?
Running two versions simultaneously. Traffic goes to Blue (old). Green (new) is tested privately. If green passes health checks, traffic flips to green. If not, users stay on blue. Result: Zero downtime.

### 2. What is OIDC Authentication?
GitHub generates a temporary token. GitHub sends token to AWS. AWS checks if token is valid (trust policy). If yes, AWS issues temporary AWS credentials. No long-lived keys stored in GitHub. Result: Secure, no secrets in git.

### 3. What is CodeDeploy?
AWS service that orchestrates the blue-green swap. It:
- Starts new tasks (green)
- Checks if they're healthy
- Flips the load balancer listener
- Drains and terminates old tasks
Result: Automated deployment with built-in safety checks.

### 4. What is Terraform State?
Record of all resources created by Terraform. When you run "terraform apply", Terraform:
- Reads current state
- Reads desired state (terraform.tf)
- Figures out what changed
- Creates/updates/deletes resources
- Saves new state
Result: Reproducible, idempotent infrastructure (can safely re-run).

### 5. What is a Health Check?
ALB calls `GET /health` every 15 seconds. If it gets 200 OK, task is healthy. If it fails 3 times, CodeDeploy assumes version is broken and rolls back. Result: Automatic broken-version detection.

---

## The 36 Resources Created by Terraform

| Category | Count | Examples |
|----------|-------|----------|
| **Networking** | 5 | VPC, IGW, subnets, route table |
| **Security** | 2 | ALB SG, ECS SG |
| **Load Balancing** | 5 | ALB, 2 target groups, 2 listeners |
| **Container Registry** | 1 | ECR repository |
| **Compute** | 3 | ECS cluster, task definition, service |
| **IAM** | 11 | 3 roles, 8 attachments, OIDC provider |
| **Logging** | 1 | CloudWatch log group |
| **Deployment** | 2 | CodeDeploy app, deployment group |
| **Monitoring** | 5 | 5 alarms (optional) |
| **Notifications** | 1 | SNS topic (optional) |
| **Dashboard** | 1 | CloudWatch dashboard (optional) |

---

## Failure Modes & What Happens

| Failure | Trigger | Impact | User Sees | Recovery |
|---------|---------|--------|-----------|----------|
| Health check fails | GET /health ≠ 200 | Automatic rollback | Old version continues | Auto-healed ✓ |
| Docker push fails | 403 Forbidden | Pipeline stops | Old version continues | Fix & redeploy |
| App crashed on startup | ECS task exits | Health check fails | Old version continues | Auto-healed ✓ |
| ALB unreachable | SG blocks traffic | Cannot reach app | Error page | Check SG rules |
| Task definition bad | Invalid JSON | Deployment blocked | Old version continues | Fix config & retry |
| GitHub auth fails | OIDC trust policy mismatch | Cannot access AWS | Pipeline blocked | Fix trust policy |
| Terraform plan fails | Invalid syntax | Cannot apply | Old state keeps running | Fix terraform code |

---

## Important Numbers

| Item | Value | Why |
|------|-------|-----|
| Health check interval | 15 seconds | Detect problems quickly |
| Healthy threshold | 2 checks | Avoid false positives |
| Unhealthy threshold | 3 failures | Give app time to stabilize |
| Health check timeout | 5 seconds | Each check must respond quickly |
| Deregistration delay | 10 seconds | Gracefully drain connections |
| Container port | 8000 | FastAPI default for uvicorn |
| CPU per task | 256 (0.25 vCPU) | Minimum for AWS Fargate |
| Memory per task | 512 MB | Minimum for AWS Fargate |
| Desired count | 2 | Redundancy + load balancing |
| AWS region | us-east-2 | Ohio (central US) |
| ALB ports | 80, 9000 | 80=prod, 9000=test |
| AWS ECR retention | 7 days | CloudWatch logs retention |
| Fargate pricing | ~$0.05/hour | 2 tasks × 2 regions |
| ALB pricing | ~$16/month | Fixed cost per ALB |

---

## Command Reference

### Local Commands

```bash
# Setup
aws configure --profile bluegreen           # Configure AWS
gh auth login                                # Login to GitHub
./deploy.sh --create-tfvars                 # Create config

# Validation
./scripts/validate-config.sh                 # Check config
pytest -v                                    # Run tests
docker build -t test:latest .               # Build image locally
docker run -p 8000:8000 test:latest         # Run locally

# Deployment
export AWS_PROFILE=bluegreen
./deploy.sh --skip-tests                    # Deploy
./deploy.sh --destroy                       # Delete all resources
./deploy.sh --preflight-only                # Just validate setup

# Monitoring
terraform -chdir=terraform output           # Show outputs
aws logs tail /ecs/bluegreen-test2 --follow # Watch logs
curl http://ALB_DNS/health                  # Test endpoint
aws elbv2 describe-target-health ...         # Check target health
```

### AWS CLI Queries

```bash
# Resources
aws ecr describe-repositories --profile bluegreen
aws ecs describe-services --cluster bluegreen-test2-cluster --services bluegreen-test2-service
aws elbv2 describe-load-balancers

# Deployment status
aws ecs list-tasks --cluster bluegreen-test2-cluster
aws deploy list-deployments --application-name bluegreen-test2-app

# Logs
aws logs tail /ecs/bluegreen-test2 --follow
aws logs filter-log-events --log-group-name /ecs/bluegreen-test2 --filter-pattern '"ERROR"'

# Health
aws elbv2 describe-target-health --target-group-arn <TG_ARN>
```

### GitHub Actions Queries

```bash
# Pipeline
gh run list --repo OWNER/REPO --branch main
gh run view RUN_ID --repo OWNER/REPO --log
gh run watch RUN_ID                         # Watch in real-time

# Variables/Secrets
gh variable set AWS_ROLE_ARN --body <ARN>
gh secret list --repo OWNER/REPO
```

---

## File Edit Checklist

### Must Edit Before First Deploy

- [ ] `terraform/terraform.tfvars`
  - Set `github_repo` to match your repo
  - Set `aws_region` if not us-east-2
  - Set `project_name` (optional, auto-derived)

- [ ] GitHub secrets
  - Set `AWS_ROLE_ARN` to the role from terraform output

### Safe to Edit Anytime

- [ ] `app/main.py` (application logic)
- [ ] `app/templates/index.html` (UI)
- [ ] `requirements.txt` (dependencies)
- [ ] `tests/test_app.py` (tests)
- [ ] `docs/` (documentation)

### Dangerous - Understand Before Editing

- [ ] `terraform/main.tf` (infrastructure - 36 resources!)
- [ ] `.github/workflows/deploy.yml` (CI/CD - must work correctly!)
- [ ] `Dockerfile` (container - must include all dependencies!)

### Never Edit

- [ ] `.terraform.lock.hcl` (Terraform manages this)
- [ ] Generated files in .terraform/ (Terraform manages this)
- [ ] Git history (never force-push!)

---

## Deployment Success Checklist

```
Before Pushing Code:
☐ All tests pass locally (pytest -v)
☐ Docker builds and runs (docker build . && docker run -p 8000:8000 ...)
☐ Health endpoint works (curl http://localhost:8000/health)
☐ Config validates (./scripts/validate-config.sh)

Before First Deploy:
☐ AWS credentials configured (aws sts get-caller-identity)
☐ GitHub SSH keys setup (gh auth status)
☐ GitHub Secrets set (AWS_ROLE_ARN)
☐ terraform/terraform.tfvars created

During Deploy:
☐ Local steps succeed (tests, docker, ECR push)
☐ Terraform apply succeeds (36 resources created)
☐ GitHub Actions triggers (gh run list)
☐ All pipeline jobs pass (gh run view)

After Deploy:
☐ ALB is responding (curl http://ALB_DNS)
☐ Health check passes (curl http://ALB_DNS/health)
☐ Both listeners work (:80 prod, :9000 test)
☐ Logs show successful deployment (aws logs tail)

Rollback if Needed:
☐ Manual: git revert + git push
☐ Automatic: Health check fails → auto-rollback (happens within 30s)
```

---

## Three Ways to Deploy

### 1. Full Deploy (Recommended First Time)
```bash
./deploy.sh
```
Runs: tests → ECR → Terraform → GitHub Actions → CodeDeploy → smoke tests
Time: ~12 minutes

### 2. Fast Deploy (Iterating on App)
```bash
./deploy.sh --skip-tests
```
Skips local tests (assume already passing)
Time: ~10 minutes

### 3. Destroy & Restart (If Broken)
```bash
./deploy.sh --destroy          # Confirm with "DELETE"
./deploy.sh --skip-tests
```
Deletes all AWS resources and rebuilds from scratch
Time: ~15 minutes (5 min destroy + 10 min rebuild)

---

## Reading Level 1 (Essential)

1. **This file** (you're reading it)
2. **ARCHITECTURE_ANALYSIS.md** - Understand what each piece does
3. **terraform/main.tf** - See the infrastructure
4. **IMPORTANT_FILES.md** - Know which files do what

**Time:** 1 hour

---

## Reading Level 2 (Complete Understanding)

Add to Level 1:
- **DEBUG_STRATEGY.md** - How to fix when things break
- **.github/workflows/deploy.yml** - CI/CD pipeline
- **app/main.py** - Application code
- **Dockerfile** - Container specification

**Time:** 2 hours total

---

## Reading Level 3 (Deep Expertise)

Add to Level 2:
- **docs/06-oidc-explained.md** - OIDC authentication deep dive
- **app/observability.py** - Logging and metrics
- **terraform/monitoring.tf** - Alarms and dashboards
- **appspec.yaml** - CodeDeploy configuration
- **tests/test_app.py** - Test suite

**Time:** 3-4 hours total

---

## Common Questions Answered

**Q: Can I deploy to a different AWS region?**
A: Yes, change `aws_region` in terraform.tfvars to any AWS region.

**Q: Can I change the ALB ports?**
A: Yes, search `aws_lb_listener` in terraform/main.tf and update ports.

**Q: Can I deploy to a different GitHub organization?**
A: Yes, change `github_repo` in terraform.tfvars.

**Q: Can I delete the monitoring/alarms to save costs?**
A: Yes, they're optional. Delete the monitoring.tf resources.

**Q: What if a task crashes after deployment?**
A: Health check fails → automatic rollback (within 30 seconds).

**Q: What if I need to rollback manually?**
A: Run `./deploy.sh --destroy` then `./deploy.sh` with an older git commit checked out.

**Q: How much does this cost?**
A: ~$50-60/month (ALB $16 + 2 Fargate tasks $0.05/hr + storage + data transfer).

**Q: Can I run more than 2 tasks?**
A: Yes, change `desired_count` in terraform.tfvars.

**Q: Can I run smaller/cheaper tasks?**
A: 256 CPU + 512 MB is Fargate minimum. No smaller option.

**Q: What if GitHub Actions CI is blocked/slow?**
A: Check GitHub Actions status page. Usually takes 2-5 minutes total.

---

## Recovery Procedures

### If OIDC Auth Fails
```bash
# Get the subject claim format from GitHub
gh api /repos/OWNER/REPO/actions/oidc/customization/sub

# Update terraform/main.tf to accept both formats
# Lines 465-475: Add wildcard pattern for immutable format

# Re-apply Terraform
terraform -chdir=terraform apply -auto-approve
```

### If ECR Push Fails (403)
```bash
# Get ECR credentials fresh
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
aws ecr get-login-password --region us-east-2 | \
  docker login --username AWS --password-stdin $ACCOUNT.dkr.ecr.us-east-2.amazonaws.com

# Retry push
docker push $ACCOUNT.dkr.ecr.us-east-2.amazonaws.com/bluegreen-test2:latest
```

### If Health Check Keeps Failing
```bash
# Check logs
aws logs tail /ecs/bluegreen-test2 --follow

# Test locally
docker build -t test:latest .
docker run -p 8000:8000 test:latest
curl http://localhost:8000/health        # Should return 200 OK

# If fails: Fix app/main.py
# If works: Push and redeploy
```

### If Can't Reach ALB
```bash
# Get ALB DNS name
ALB=$(terraform -chdir=terraform output -raw app_url)

# Test connectivity
curl -v http://$ALB

# Check if ALB is running
aws elbv2 describe-load-balancers

# Check target health
aws elbv2 describe-target-health --target-group-arn <TG_ARN>
```

---

## Success Metrics

After deployment completes, verify:

```
✓ curl http://ALB_URL          → 200 OK (shows colored page)
✓ curl http://ALB_URL/health   → 200 OK ({"status": "ok"})
✓ curl http://ALB_URL:9000     → 200 OK (green test listener)
✓ curl http://ALB_URL/metrics  → 200 OK (Prometheus format)

✓ Both tasks running: aws ecs describe-services --cluster...
✓ No alarms firing: aws cloudwatch describe-alarms --state-value ALARM
✓ Logs showing traffic: aws logs tail /ecs/bluegreen-test2
✓ GitHub Actions green: gh run view RUN_ID
```

**Deployment = Success** when all 4 endpoints return 200 and AWS resources are healthy.

---

## Next Steps

1. **First Time?** → Start with ARCHITECTURE_ANALYSIS.md
2. **Ready to Deploy?** → Follow the IMPORTANT_FILES.md checklist
3. **Something Broken?** → Check DEBUG_STRATEGY.md
4. **Want Details?** → Read the actual code files

**Happy deploying! 🚀**
