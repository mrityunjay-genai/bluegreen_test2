# Troubleshooting

## Configuration Errors

### "terraform/terraform.tfvars not found"

**Problem:** You haven't created the configuration file yet

**Solution:**
```bash
./deploy.sh --create-tfvars
# Script will create terraform/terraform.tfvars interactively
```

Or manually:
```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
vim terraform/terraform.tfvars
# Edit: github_repo = "your-username/your-repo"
```

See [07-configuration.md](07-configuration.md)

---

### "github_repo invalid format"

**Problem:** The github_repo in terraform/terraform.tfvars is incorrect

**Check:**
```hcl
# ❌ WRONG
github_repo = "bluegreen_deployment"  # Missing owner
github_repo = "alice/bluegreen_deployment/"  # Extra slash

# ✅ CORRECT
github_repo = "alice/bluegreen_deployment"
```

Must be: `owner/repo`

**Fix:** Edit `terraform/terraform.tfvars` and correct it

---

### "Configuration validation failed"

**Problem:** One or more configuration values are invalid

**Debug:**
```bash
./scripts/validate-config.sh
# Shows exactly which validation failed
```

**Common fixes:**
- github_repo format is wrong (should be owner/repo)
- github_repo doesn't match your git remote URL
- AWS region is invalid (see `aws ec2 describe-regions`)

---

## Deployment Errors

### "Could not create the ECR repository"

**Problem:** Terraform failed to create the ECR registry

**Likely causes:**
- AWS credentials not configured: `aws configure --profile bluegreen`
- AWS user doesn't have ECR permissions
- Repository name already exists in AWS (try different project_name)

**Fix:**
```bash
# Check AWS creds work
aws sts get-caller-identity --profile bluegreen

# Try again
./deploy.sh --skip-tests
```

---

### "docker push to ECR failed"

**Problem:** Docker couldn't push the image to ECR

**Likely causes:**
- AWS CLI not installed or outdated
- Docker daemon not running
- Network connectivity issue

**Fix:**
```bash
# Restart Docker
docker info  # Should show: "Containers: X"

# Try again
./deploy.sh --skip-tests
```

---

## GitHub Actions Errors

### "OIDC role does not trust this repository"

**Problem:** GitHub Actions can't assume the IAM role

**Likely causes:**
- github_repo in terraform/terraform.tfvars doesn't match your actual GitHub repo
- Role was created for a different repository

**Fix:**
```bash
# Check your actual GitHub repo
git remote -v
# Should show something like:
# origin  https://github.com/alice/bluegreen_deployment (fetch)

# Update terraform/terraform.tfvars
github_repo = "alice/bluegreen_deployment"

# Redeploy to create a new role
./deploy.sh --destroy
./deploy.sh --skip-tests
```

---

### "AWS_ROLE_ARN secret not found"

**Problem:** GitHub Actions can't find the AWS_ROLE_ARN secret

**Likely causes:**
- deploy.sh hasn't set it yet (first time setup)
- GitHub CLI not logged in
- Wrong repository

**Fix:**
```bash
# Check you're logged in to GitHub
gh auth status

# Try again - deploy.sh sets it automatically
./deploy.sh --skip-tests

# Manually set if needed
gh secret set AWS_ROLE_ARN --body "arn:aws:iam::123456789012:role/..." --repo your-username/your-repo
```

---

## Application Errors

### "Health check failed"

**Problem:** CodeDeploy rolled back because the app wasn't responding on /health

**Likely causes:**
- App crashed or failed to start
- Port 8000 is blocked in security group
- Application code has a bug

**Debug:**
```bash
# Check CloudWatch logs
aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen

# Or in AWS Console: CloudWatch → Log Groups → /ecs/bluegreen

# Check the app locally
docker build -t bluegreen:test .
docker run -p 8000:8000 bluegreen:test
curl http://localhost:8000/health
```

---

### "Smoke test failed"

**Problem:** Deployment succeeded but the smoke test curl failed

**Likely causes:**
- Load balancer still warming up
- DNS not resolved yet
- Application not responding

**Fix:**
Wait a minute and try manually:
```bash
curl http://your-load-balancer-dns/health
```

---

## AWS Costs

### "My bill is too high"

**Solution:**
```bash
./deploy.sh --destroy
```

This deletes all AWS resources. No more charges.

---

## Getting Help

**For detailed setup:**
- [05-setup-guide.md](05-setup-guide.md) — Step-by-step walkthrough
- [07-configuration.md](07-configuration.md) — All configuration options
- [06-oidc-explained.md](06-oidc-explained.md) — Why OIDC is used

**For specific topics:**
- [04-aws-setup.md](04-aws-setup.md) — AWS configuration
- [03-github-setup.md](03-github-setup.md) — GitHub configuration

**For logs:**
```bash
# View all logs
aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen

# View GitHub Actions logs
gh run view <run-id> --log-failed
```
