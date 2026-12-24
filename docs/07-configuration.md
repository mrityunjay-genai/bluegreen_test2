# Configuration Reference: terraform/terraform.tfvars

**The ONLY file you customize.**

---

## File Location

```
bluegreen_deployment/
  ├── terraform/
  │   ├── terraform.tfvars         ← YOU EDIT THIS
  │   ├── terraform.tfvars.example (template)
  │   ├── variables.tf             (do not edit)
  │   ├── main.tf                  (do not edit)
  │   └── outputs.tf               (do not edit)
  └── deploy.sh                    (do not edit)
```

---

## File Format

It's HCL (HashiCorp Configuration Language), similar to JSON:

```hcl
# Comments start with #

# String values use quotes
github_repo = "alice/bluegreen_deployment"

# Optional values can be commented out
# aws_region = "us-east-2"
```

---

## Configuration Variables

### REQUIRED: github_repo

**What it does:** Tells AWS to trust this GitHub repository

**Format:** `owner/repo` (from https://github.com/owner/repo)

**Example:**
```hcl
github_repo = "alice/bluegreen_deployment"
github_repo = "my-company/my-app"
github_repo = "john-smith/monorepo-services"
```

**What happens:**
- Terraform creates an IAM role trusting ONLY this repository
- GitHub Actions can deploy only from this repository
- Other repositories cannot access your AWS resources

---

### OPTIONAL: aws_region

**What it does:** AWS region where everything is created

**Default:** us-east-2 (Ohio, USA)

**Common regions:**
```hcl
aws_region = "us-east-2"      # Ohio (US East)
aws_region = "us-west-1"      # California (US West)
aws_region = "eu-west-1"      # Ireland (Europe)
aws_region = "ap-southeast-1" # Singapore (Asia)
```

**Find all regions:**
```bash
aws ec2 describe-regions --query "Regions[*].[RegionName,RegionEndpoint]" --output table
```

**What happens:**
- VPC created in this region
- ECR registry in this region
- ECS cluster in this region
- Load balancer in this region
- Database logs in this region
- Alarms in this region

---

### OPTIONAL: project_name

**What it does:** Name prefix for all AWS resources

**Default:** Auto-derived from github_repo (replace "/" with "-")

**Examples:**
```hcl
# If NOT set:
github_repo = "alice/bluegreen_deployment"
# project_name automatically becomes: alice-bluegreen_deployment

# If you DO set it:
project_name = "my-app"
# Resources become: my-app, my-app-cluster, my-app-service, etc.
```

**What it affects:**
- ECR repository name
- ECS cluster name
- Load balancer name
- CloudWatch log group name
- Alarms names
- All AWS resource names

**Naming rules:**
- Lowercase letters, numbers, hyphens, underscores
- Must start with letter
- Keep it short (AWS has name length limits)

---

### OPTIONAL: desired_count

**What it does:** How many copies of your app run simultaneously

**Default:** 2

**Examples:**
```hcl
desired_count = 1  # Dev environment (cheapest)
desired_count = 2  # Prod (high availability)
desired_count = 3  # Very high traffic
```

**What it means:**
- 1 = One container running (if it fails, downtime)
- 2 = Two containers running (one per availability zone, automatic failover)
- 3+ = Three or more containers (load balanced across all)

**Recommendation:** Use 2+ for production

---

### OPTIONAL: alert_email

**What it does:** Email address for CloudWatch alarms

**Default:** Empty (no emails)

**Example:**
```hcl
alert_email = "ops@mycompany.com"
alert_email = "alice@example.com"
alert_email = ""  # No emails
```

**What happens:**
- CloudWatch alarms send emails to this address
- When error rate spikes, you get emailed
- When CPU is high, you get emailed
- When app is unhealthy, you get emailed

**Important:** AWS will send you a confirmation email once. Click the link or emails won't work.

---

## Complete Examples

### Example 1: Minimal (Just the Required Field)
```hcl
# terraform/terraform.tfvars

github_repo = "alice/bluegreen_deployment"

# Everything else uses defaults:
# - AWS region: us-east-2
# - Project name: alice-bluegreen_deployment (auto-derived)
# - Desired count: 2
# - Alert email: none
```

### Example 2: Different Region
```hcl
github_repo = "bob/my-app"
aws_region = "eu-west-1"

# This creates everything in Ireland
```

### Example 3: Custom Project Name
```hcl
github_repo = "startup/product"
project_name = "platform"

# Resources named: platform, platform-cluster, platform-service, etc.
```

### Example 4: Everything Custom
```hcl
github_repo = "enterprise/backend-service"
aws_region = "ap-southeast-1"
project_name = "api-prod"
desired_count = 3
alert_email = "platform-team@company.com"

# High-availability setup in Asia
```

---

## What Happens After You Save

When you save terraform/terraform.tfvars and run `./deploy.sh`:

1. **deploy.sh reads your config**
   ```bash
   source terraform/terraform.tfvars
   GITHUB_REPO="alice/bluegreen_deployment"
   AWS_REGION="us-east-2"
   # etc.
   ```

2. **Terraform validates it**
   ```bash
   terraform validate
   ```

3. **Terraform applies it**
   ```bash
   terraform apply -var="github_repo=alice/bluegreen_deployment" ...
   ```

4. **Resources are created with your names**
   ```
   - ECR: alice-bluegreen_deployment
   - Cluster: alice-bluegreen_deployment-cluster
   - Service: alice-bluegreen_deployment-service
   - etc.
   ```

5. **GitHub secret is set**
   ```bash
   gh secret set AWS_ROLE_ARN --body "arn:aws:..."
   ```

---

## Terraform Outputs

After deployment, run:
```bash
terraform -chdir=terraform output
```

You'll see:
```
app_url = "http://alice-bluegreen-alb-1234567890.us-east-2.elb.amazonaws.com"
ecr_repository_name = "alice-bluegreen_deployment"
ecs_cluster_name = "alice-bluegreen_deployment-cluster"
github_actions_role_arn = "arn:aws:iam::123456789012:role/alice-bluegreen_deployment-github-oidc-role"
# ... and more
```

**Save these links:**
- app_url: Visit your live app
- cloudwatch_dashboard_url: Monitor everything
- log_group_name: View detailed logs

---

## What You CANNOT Change After Deploy

These are set once at creation time:

- ❌ github_repo (would require new IAM role)
- ❌ aws_region (would require new infrastructure)

**If you need to change them:**
1. Run: `./deploy.sh --destroy`
2. Edit terraform/terraform.tfvars
3. Run: `./deploy.sh --skip-tests`

This is safe because Terraform manages the infrastructure.

---

## Common Mistakes

### Mistake 1: Wrong GitHub Repo Format
```hcl
# ❌ WRONG
github_repo = "bluegreen_deployment"  # Missing owner
github_repo = "alice/bluegreen_deployment/"  # Extra slash
github_repo = "alice bluegreen_deployment"  # Space instead of slash

# ✅ CORRECT
github_repo = "alice/bluegreen_deployment"
```

### Mistake 2: Quotes Missing
```hcl
# ❌ WRONG
github_repo = alice/bluegreen_deployment  # No quotes

# ✅ CORRECT
github_repo = "alice/bluegreen_deployment"  # With quotes
```

### Mistake 3: Invalid AWS Region
```hcl
# ❌ WRONG
aws_region = "us-middle"  # Doesn't exist

# ✅ CORRECT
aws_region = "us-east-2"  # Valid region
```

---

## Validation

Before deploying, validate your configuration:

```bash
./scripts/validate-config.sh
```

This checks:
- File exists
- github_repo format is correct
- github_repo matches git remote
- Terraform syntax is valid

---

## Related Documentation

- [05-setup-guide.md](05-setup-guide.md) — How to create this file
- [06-oidc-explained.md](06-oidc-explained.md) — Why OIDC (github_repo)
- [04-aws-setup.md](04-aws-setup.md) — AWS region details

---

**Key Rule:** This is the ONLY configuration file you need to edit. Everything else is automatic.
