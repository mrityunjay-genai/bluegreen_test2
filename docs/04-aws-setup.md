# AWS Setup

## Prerequisites

- AWS account (free tier OK)
- AWS CLI v2 installed (`aws --version`)
- An access key created in AWS IAM

## AWS Profile Configuration

Create a named profile for this project:

```bash
aws configure --profile bluegreen
```

You'll be prompted for:
- **AWS Access Key ID** → Get from AWS Console (IAM > Users > Security Credentials)
- **AWS Secret Access Key** → Get from AWS Console (save it somewhere safe)
- **Region** → us-east-2 (or your preferred region)
- **Output format** → json

Verify it works:

```bash
aws sts get-caller-identity --profile bluegreen
```

Expected output:
```json
{
    "UserId": "AIDAI...",
    "Account": "123456789012",
    "Arn": "arn:aws:iam::123456789012:user/your-username"
}
```

## IAM Permissions

Your AWS user needs these permissions:

- EC2 (for VPC, subnets, security groups)
- ECS (for Fargate tasks)
- ECR (for container registry)
- IAM (for roles and policies)
- CloudWatch (for logs and alarms)
- Elastic Load Balancer (for ALB)
- CodeDeploy (for blue-green deployment)

**Easy way:** Use an IAM policy with `AdministratorAccess` or see [04-detailed-iam-setup.md](04-detailed-iam-setup.md) for minimal permissions.

## Terraform Creates Everything

**You don't need to manually create any AWS resources.**

When you run `./deploy.sh`:

1. Terraform creates a VPC with public subnets
2. Terraform creates security groups
3. Terraform creates the ECR registry
4. Terraform creates the ECS cluster and service
5. Terraform creates the Application Load Balancer
6. Terraform creates the IAM roles (including OIDC role)
7. Terraform creates CloudWatch logs and alarms
8. Terraform creates CodeDeploy configuration

**All automatic.** You just need the AWS profile configured.

## AWS Region

The region is configured in `terraform/terraform.tfvars`:

```hcl
aws_region = "us-east-2"  # Change this to deploy to a different region
```

**Note:** AWS resources created in one region stay there. To move regions:

1. Edit `terraform/terraform.tfvars`
2. Run `./deploy.sh --destroy` (deletes old region's resources)
3. Run `./deploy.sh --skip-tests` (creates in new region)

## AWS Costs

**What you're paying for:**

- Application Load Balancer: ~$16/month
- ECS Fargate: ~$10-20/month (depends on task size)
- NAT Gateway (if used): ~$32/month

**What you're NOT paying for:**

- EC2 instances (using Fargate instead)
- RDS database (using public route, no NAT)

**To stop charges:**

```bash
./deploy.sh --destroy
```

This deletes all AWS resources. No more charges.

## Security Best Practices

✅ Use an IAM user (not root account)  
✅ Create and rotate access keys every 90 days  
✅ Use `--profile` to isolate projects  
✅ Never commit AWS credentials to Git (they're in `~/.aws/credentials`, not committed)  

**No AWS credentials in GitHub:**
- deploy.sh uses your `~/.aws/credentials` file
- GitHub Actions uses OIDC (see [06-oidc-explained.md](06-oidc-explained.md))

## Next Steps

1. Configure your AWS profile (`aws configure --profile bluegreen`)
2. Verify it works (`aws sts get-caller-identity --profile bluegreen`)
3. Go to [02-quick-start.md](02-quick-start.md) to deploy
