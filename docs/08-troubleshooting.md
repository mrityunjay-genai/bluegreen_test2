# Troubleshooting Guide

## Deployment Failures

### Error: Docker is not running

**Symptom:**
```
[FAILED] Docker is installed but not running. Start it and try again.
```

**Solution:**
1. Open Docker Desktop (Applications → Docker)
2. Wait for it to fully start (look for the Docker icon in menu bar)
3. Try deployment again

### Error: AWS credentials not found

**Symptom:**
```
[FAILED] AWS profile 'bluegreen' not configured or invalid
```

**Solution:**
```bash
aws configure --profile bluegreen
# Enter your AWS Access Key ID
# Enter your AWS Secret Access Key
# Region: us-east-2
# Output: json

# Verify:
aws sts get-caller-identity --profile bluegreen
```

### Error: GitHub SSH authentication failed

**Symptom:**
```
[FAILED] SSH authentication failed for git@github-genai
```

**Solution:**
```bash
# 1. Check SSH keys are loaded
ssh-add -l
# If empty, add your key:
ssh-add ~/.ssh/id_rsa

# 2. Test SSH connection
ssh -T git@github-genai
# Should show: "Hi [username]! You've successfully authenticated..."

# 3. If still failing, check git remote URL
cd /path/to/bluegreen_test
git remote -v
# Should show git@github-genai:your-org/bluegreen_test.git

# 4. If wrong, fix it:
git remote set-url origin git@github-genai:your-org/bluegreen_test.git
```

### Error: Terraform apply failed

**Symptom:**
```
[FAILED] terraform apply failed
```

**Solution:**
Check the specific error:
```bash
export AWS_PROFILE=bluegreen
terraform -chdir=terraform plan

# Look for the error message
# Common causes:
# 1. IAM permissions insufficient
# 2. Resource quota exceeded in AWS region
# 3. VPC limits reached
# 4. Terraform state corruption

# Retry after fixing:
./deploy.sh --skip-tests
```

### Error: GitHub Actions pipeline failed

**Symptom:**
```
[warn] The pipeline did not succeed (conclusion: 'failure').
```

**Solution:**
```bash
# View the failed run
gh run list --limit 5

# View the specific error
gh run view [run-id] --log-failed

# Common failures:
# 1. Tests failed: pytest issues in app/
# 2. Docker build failed: Dockerfile syntax error
# 3. AWS authentication: secrets not set in GitHub
# 4. ECS deployment: task definition invalid
```

## GitHub Actions Specific Errors

### Error: Secrets not set

**Symptom:**
```
GitHub Actions: 'aws-secret-access-key' must be provided if 'aws-access-key-id' is provided
```

**Solution:**
```bash
# Set both secrets
gh secret set AWS_ACCESS_KEY_ID --body "your-key-id" --repo your-org/bluegreen_test
gh secret set AWS_SECRET_ACCESS_KEY --body "your-secret" --repo your-org/bluegreen_test

# Verify:
gh secret list --repo your-org/bluegreen_test
```

### Error: ECR authentication failed

**Symptom:**
```
GitHub Actions: Failed to get authorization token from ECR
```

**Solution:**
```bash
# Verify AWS credentials in GitHub secrets
gh secret list

# Verify IAM user has ECR permissions
aws ecr describe-repositories --region us-east-2 --profile bluegreen

# If IAM user lacks permissions, add them and update GitHub secrets
```

### Error: CodeDeploy deployment failed

**Symptom:**
```
CodeDeploy: Deployment failed - health checks failed
```

**Solution:**
```bash
# Check ECS task logs
aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen

# Check ALB health
aws elbv2 describe-target-health --target-group-arn [arn] --region us-east-2 --profile bluegreen

# Check the application responds to /health
curl http://[alb-url]/health
# Should return 200 OK

# If app doesn't start, check container logs
aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen --start "30 minutes ago"
```

## Local Testing Issues

### Error: Tests fail locally

**Symptom:**
```
pytest: FAILED tests/...
```

**Solution:**
```bash
# 1. Install test dependencies
pip install -r requirements-dev.txt

# 2. Run tests with verbose output
pytest -v --tb=short

# 3. Check if app is not running on port 8000
lsof -i :8000
# If running, kill it:
pkill -f "python.*uvicorn"

# 4. Run tests again
pytest -v
```

### Error: Docker build fails locally

**Symptom:**
```
Docker: ERROR: failed to solve with frontend dockerfile.v0
```

**Solution:**
```bash
# 1. Check Dockerfile syntax
docker build -t bluegreen:test .

# 2. If syntax error, check Dockerfile
cat Dockerfile

# 3. Common issues:
# - Missing FROM line
# - Invalid RUN commands
# - Missing files (COPY failures)

# 4. Build with verbose output
docker build -t bluegreen:test . --progress=plain
```

## AWS Console Verification

If deployment "succeeds" but app doesn't work:

1. **Check ECS Task Status:**
   - AWS Console → ECS → Clusters → bluegreen-cluster
   - Check tasks are running (desired count = running count)
   - Check task logs for errors

2. **Check ALB Health:**
   - AWS Console → EC2 → Load Balancers → bluegreen-alb
   - Click target groups
   - Check targets show as "Healthy" (green)

3. **Check CloudWatch Logs:**
   ```bash
   aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen
   ```

4. **Check CloudWatch Metrics:**
   - AWS Console → CloudWatch → Dashboards → bluegreen-overview
   - Look for CPU, memory, request count

## Cleanup & Recovery

**If deployment is stuck:**
```bash
# Cancel the GitHub Actions run
gh run cancel [run-id]

# Wait a few minutes for resources to settle
sleep 60

# Try deployment again
export AWS_PROFILE=bluegreen
./deploy.sh --skip-tests
```

**If you need a clean slate:**
```bash
# Destroy everything
export AWS_PROFILE=bluegreen
./deploy.sh --destroy

# Wait 5 minutes
sleep 300

# Start fresh
./deploy.sh --skip-tests
```

**If Terraform state is corrupted:**
```bash
# Backup current state
cp terraform/terraform.tfstate terraform/terraform.tfstate.backup

# Destroy everything
export AWS_PROFILE=bluegreen
./deploy.sh --destroy

# If that fails, force-destroy from AWS console:
# - Terminate ECS tasks
# - Delete ALB
# - Delete target groups
# - Then try deployment again
```

## Getting Help

If you encounter an error not listed here:

1. **Check the logs:**
   ```bash
   # Deployment logs
   cat deploy_run.log
   
   # GitHub Actions logs
   gh run view [run-id] --log
   
   # ECS logs
   aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen
   
   # CloudWatch logs
   AWS Console → CloudWatch → Log Groups → /ecs/bluegreen
   ```

2. **Check the terraform state:**
   ```bash
   terraform -chdir=terraform state list
   terraform -chdir=terraform state show [resource-name]
   ```

3. **Enable verbose output:**
   ```bash
   # For terraform
   export TF_LOG=DEBUG
   ./deploy.sh --skip-tests
   
   # For AWS CLI
   aws --debug [command]
   ```

4. **Check [00-project-overview.md](00-project-overview.md) architecture** to understand what should exist

## Prevention

- Always run tests locally first: `pytest -v`
- Always test Docker locally: `docker build -t bluegreen:test .`
- Always verify AWS credentials: `aws sts get-caller-identity --profile bluegreen`
- Always verify SSH: `ssh -T git@github-genai`
- Keep deployment logs: `./deploy.sh --skip-tests 2>&1 | tee deploy.log`
