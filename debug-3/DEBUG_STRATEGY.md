# Debugging Strategy for Blue-Green Deployment

## Debugging Workflow (Decision Tree)

```
ISSUE: Deployment Failed
│
├─ Error: "Not authorized to perform sts:AssumeRoleWithWebIdentity"
│  └─► ROOT CAUSE: OIDC Trust Policy Mismatch
│      CHECK: 1. Run: gh api /repos/OWNER/REPO/actions/oidc/customization/sub
│               2. See if subject claim contains @ (immutable) or just owner/repo (classic)
│               3. Trust policy must accept BOTH formats
│      FIX: Update terraform/main.tf lines 465-475 (add wildcard pattern)
│
├─ Error: "terraform: command not found"
│  └─► ROOT CAUSE: Missing Terraform in GitHub Actions
│      CHECK: 1. Verify .github/workflows/deploy.yml has hashicorp/setup-terraform
│               2. Version should be 1.9+
│      FIX: Add setup-terraform@v3 step before terraform usage
│
├─ Error: "Warning: No outputs found"
│  └─► ROOT CAUSE: Terraform Backend Not Configured
│      CHECK: 1. terraform init -backend=false (explicitly disables backend)
│               2. No .terraform directory (no state file)
│      FIX: Derive resource names from repo name instead (deterministic)
│            Query AWS directly for unpredictable names (ALB DNS)
│
├─ Error: "403 Forbidden" on docker push
│  └─► ROOT CAUSE: ECR Token Expiration
│      CHECK: 1. How long between docker build and docker push?
│               2. Are credentials refreshed immediately before push?
│               3. Is aws ecr get-login-password in same step?
│      FIX: Get ECR credentials immediately before push
│            Avoid delays between login and push operations
│
├─ Error: "Health check failed" / Automatic rollback
│  └─► ROOT CAUSE: Application health check broken or timeout
│      CHECK: 1. curl http://APP/health
│               2. Check logs: aws logs tail /ecs/bluegreen-test2 --follow
│               3. Is /health endpoint in app/main.py?
│      FIX: Fix application bug (not deployment bug)
│           Re-deploy with corrected code
│
├─ Error: "Task failed to start"
│  └─► ROOT CAUSE: Image pull fail or container issue
│      CHECK: 1. Image exists: aws ecr describe-images --repository-name bluegreen-test2
│               2. Task security group allows egress (pull from ECR)
│               3. Logs: aws logs tail /ecs/bluegreen-test2 --follow
│      FIX: Verify image in ECR, check security group rules
│
├─ Error: "ALB health check timeout"
│  └─► ROOT CAUSE: Container port not listening or firewall blocking
│      CHECK: 1. Container port: 8000 (defined in Dockerfile)
│               2. ECS SG allows ALB SG on port 8000
│               3. App listens on 0.0.0.0:8000 (not localhost)
│      FIX: Check app/main.py, check terraform security groups
│
├─ Error: "CodeDeploy deployment stuck"
│  └─► ROOT CAUSE: Timeout or missing appspec.yaml
│      CHECK: 1. appspec.yaml exists and is valid
│               2. wait-for-service-stability: true (GitHub workflow)
│               3. Check CodeDeploy deployment status
│      FIX: Extend timeout, verify appspec.yaml format
│
└─ Error: "Site not reachable"
   └─► ROOT CAUSE: DNS resolution or ALB not responding
       CHECK: 1. ALB exists: aws elbv2 describe-load-balancers
                2. Get DNS: terraform -chdir=terraform output app_url
                3. curl -v http://ALB_DNS
       FIX: Verify ALB is running, check security groups
```

---

## Per-Stage Debugging Checklist

### STAGE 0: Preflight Checks (Local Machine)

```bash
# 1. Tools installed?
aws --version              # AWS CLI v2
gh --version              # GitHub CLI
docker info               # Docker Desktop running
terraform --version       # Terraform 1.5+
python3 --version         # Python 3.12+
git --version             # Git

# 2. Credentials configured?
aws sts get-caller-identity --profile bluegreen    # AWS keys valid?
gh auth status                                       # GitHub logged in?
aws ecr describe-repositories --profile bluegreen   # Can reach AWS?

# 3. Configuration correct?
cat terraform/terraform.tfvars
# Should have:
#  - github_repo = "owner/repo" (matches actual repo)
#  - aws_region = "us-east-2"
#  - project_name = "bluegreen-test2"

# 4. Run preflight check
./deploy.sh --preflight-only
# Should show: "[ok] Preflight passed"
```

### STAGE 1: Local Tests

```bash
# Run tests that would normally run in GitHub Actions
python3 -m pip install -r requirements-dev.txt
python3 -m pytest -v

# If test fails:
#  - Read the test output carefully
#  - Fix the app code (app/main.py or app/observability.py)
#  - Commit and push
#  - GitHub Actions will re-test on next push
```

### STAGE 2: Docker Image Build

```bash
# Build locally to catch image issues early
docker build -t test:latest .

# If Docker build fails:
#  - Check Dockerfile for syntax errors
#  - Verify all dependencies in requirements.txt exist
#  - Test locally: docker run -p 8000:8000 test:latest
#  - Then: curl http://localhost:8000/health

# If Docker run fails:
#  - Check if port 8000 is available
#  - Check if /health endpoint exists
#  - Look at app/main.py @app.get("/health")
```

### STAGE 3: ECR Push

```bash
# Check if ECR repository exists
aws ecr describe-repositories --profile bluegreen --region us-east-2

# If ECR push fails (403):
#  - Check AWS credentials are still valid
#  - Refresh ECR login:
#    ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
#    aws ecr get-login-password --region us-east-2 | \
#      docker login --username AWS --password-stdin $ACCOUNT.dkr.ecr.us-east-2.amazonaws.com
```

### STAGE 4: Terraform Infrastructure

```bash
# Check if infrastructure exists
terraform -chdir=terraform state list

# If terraform fails:
#  - Run: terraform -chdir=terraform validate
#  - Run: terraform -chdir=terraform plan
#  - Check error messages for missing resources

# Check specific resources
aws elbv2 describe-load-balancers --region us-east-2
aws ecs describe-clusters --cluster bluegreen-test2-cluster --region us-east-2
aws ecs describe-services --cluster bluegreen-test2-cluster --services bluegreen-test2-service --region us-east-2
```

### STAGE 5: GitHub Actions Pipeline

```bash
# Watch the pipeline in real-time
gh run list --repo OWNER/REPO --branch main --limit 5
gh run view RUN_ID --repo OWNER/REPO --log
gh run view RUN_ID --repo OWNER/REPO --log-failed    # Only failed steps

# If OIDC fails:
#  - Check AWS_ROLE_ARN secret is set
#  - Verify role ARN is correct: terraform -chdir=terraform output github_actions_role_arn
#  - Check OIDC trust policy accepts subject claim:
#    gh api /repos/OWNER/REPO/actions/oidc/customization/sub

# If image push fails (403):
#  - GitHub Actions AWS session may have expired
#  - Solution: Get credentials immediately before push (same step)
#  - Avoid delays between aws ecr get-login-password and docker push
```

### STAGE 6: ECS Deployment

```bash
# Check ECS service status
aws ecs describe-services --cluster bluegreen-test2-cluster \
  --services bluegreen-test2-service --region us-east-2 \
  --query "services[0].{desired:desiredCount,running:runningCount,healthy:deployments}"

# Check task status
aws ecs list-tasks --cluster bluegreen-test2-cluster --region us-east-2
aws ecs describe-tasks --cluster bluegreen-test2-cluster \
  --tasks <TASK_ARN> --region us-east-2

# If tasks not starting:
#  - Check logs: aws logs tail /ecs/bluegreen-test2 --follow --region us-east-2
#  - Common issues:
#    1. Image doesn't exist: aws ecr describe-images --repository-name bluegreen-test2
#    2. Task can't pull image: Check ECS SG allows ECR endpoint
#    3. Container exits: Check /health endpoint exists
```

### STAGE 7: Health Checks

```bash
# Get ALB DNS name
ALB=$(aws elbv2 describe-load-balancers --region us-east-2 \
  --query "LoadBalancers[?LoadBalancerName=='bluegreen-test2-alb'].DNSName" --output text)

# Test the endpoints
curl http://$ALB              # Main page
curl http://$ALB/health      # Health check
curl http://$ALB/metrics     # Metrics
curl http://$ALB:9000        # Test (green) listener

# Check target group health
aws elbv2 describe-target-health --target-group-arn <TG_ARN> --region us-east-2

# If health check fails:
#  1. Check if container is running: aws logs tail /ecs/bluegreen-test2 --follow
#  2. SSH into ALB and curl container directly (if public IP available)
#  3. Check ECS SG allows ALB SG on port 8000
#  4. Check /health endpoint returns 200 OK
```

### STAGE 8: CodeDeploy

```bash
# List deployments
aws deploy list-deployments --application-name bluegreen-test2-app \
  --deployment-group-name bluegreen-test2-dg --region us-east-2

# Get deployment details
aws deploy get-deployment --deployment-id <DEP_ID> --region us-east-2 \
  --query "deploymentInfo.{status:status,errorInfo:errorInformation}"

# If CodeDeploy fails:
#  - CodeDeploy role may not have permissions
#  - Check: aws iam list-role-policies --role-name bluegreen-test2-codedeploy-role
#  - Verify: aws iam get-role-policy --role-name bluegreen-test2-codedeploy-role --policy-name <NAME>
```

---

## Log Analysis Quick Guide

### CloudWatch Logs

```bash
# Real-time logs
aws logs tail /ecs/bluegreen-test2 --follow --region us-east-2

# Error lines only (JSON search)
aws logs filter-log-events --log-group-name /ecs/bluegreen-test2 \
  --filter-pattern '{ $.level = "ERROR" }' --region us-east-2

# Last hour of logs
aws logs tail /ecs/bluegreen-test2 --since 1h --region us-east-2

# Search for specific string
aws logs filter-log-events --log-group-name /ecs/bluegreen-test2 \
  --filter-pattern '"health check"' --region us-east-2
```

### Common Log Patterns

| Log Pattern | Meaning | Action |
|-------------|---------|--------|
| `Connection refused` | Container not listening on :8000 | Check app/main.py startup |
| `502 Bad Gateway` | ALB can't reach container | Check ECS SG rules |
| `Health check failed` | GET /health didn't return 200 | Check /health endpoint |
| `Image not found` | ECR image doesn't exist | Check image was pushed |
| `Permission denied` | IAM role missing permission | Check role policies |
| `Timeout` | Container took too long to start | Increase timeout in Terraform |

---

## Rollback Procedures

### Automatic Rollback (Already Built In)

```
When: Health check fails 3 times
How: CodeDeploy automatically reverts to previous task definition
Time to rollback: ~30 seconds
User impact: None (old version stays on port 80)
```

### Manual Rollback (If Needed)

```bash
# Option 1: Re-deploy with specific image tag
# (Git history lets you go back to any commit)
git checkout <OLD_COMMIT>
export AWS_PROFILE=bluegreen
./deploy.sh --skip-tests

# Option 2: Destroy and re-deploy
./deploy.sh --destroy          # Confirm with "DELETE"
# Then re-deploy normally:
./deploy.sh --skip-tests

# Option 3: Update ECS service to use old task definition
# Get previous task definition:
aws ecs describe-services --cluster bluegreen-test2-cluster \
  --services bluegreen-test2-service --region us-east-2 | jq '.services[0].taskDefinition'

# List task definitions:
aws ecs list-task-definitions --region us-east-2 --sort DESC

# Update service to use old task def:
aws ecs update-service --cluster bluegreen-test2-cluster \
  --service bluegreen-test2-service --task-definition <OLD_TASK_DEF>
```

---

## Performance Troubleshooting

| Symptom | Cause | Check |
|---------|-------|-------|
| Deployment takes 10+ min | Docker layer caching miss | `docker build` time local vs CI |
| Health checks slow to pass | Container startup time | `docker run` and `curl /health` locally |
| Traffic shift delayed | ALB connection draining | Check deregistration_delay (10s default) |
| Old version lingers | Tasks not terminating | Check task termination timeout |

---

## Security Checklist

```
☐ AWS credentials never stored in Git
☐ GitHub OIDC trust policy validated
☐ ALB security group restricts to 80, 9000
☐ ECS security group restricts to ALB only
☐ ECR image scanning enabled
☐ CloudWatch logs retention set (7 days)
☐ No hardcoded secrets in environment variables
☐ IAM roles follow least privilege
☐ GitHub branch protection enabled on main
☐ Terraform state locked (if using remote backend)
```

---

## Testing Your Fixes

### Test OIDC Fix

```bash
# 1. Update terraform/main.tf with both subject claim formats
# 2. Re-apply Terraform:
terraform -chdir=terraform apply -auto-approve

# 3. Trigger GitHub Actions:
git commit -am "Test OIDC fix"
git push origin main

# 4. Check workflow:
gh run watch $(gh run list --limit 1 --query id)
# Should succeed at "Log in to AWS" step
```

### Test Configuration Loading

```bash
# 1. Manually run the configuration step:
GITHUB_REPO="mrityunjay-genai/bluegreen_test2"
PROJECT_NAME=$(echo "$GITHUB_REPO" | sed 's|.*/||' | tr '_' '-')
echo $PROJECT_NAME  # Should be: bluegreen-test2

# 2. Test AWS query:
aws elbv2 describe-load-balancers --region us-east-2 \
  --query "LoadBalancers[?Tags[?Key=='Project']].LoadBalancerName" \
  --output text
```

### Test Health Checks Locally

```bash
# 1. Start app locally
uvicorn app.main:app --reload --port 8000

# 2. Test health endpoint
curl -v http://localhost:8000/health
# Should return: 200 OK

# 3. Test main page
curl -v http://localhost:8000/

# 4. Stop app and verify 500
curl -v http://localhost:8000/
# Should timeout or return connection refused (expected)
```
