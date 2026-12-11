# AWS Account Setup

## Prerequisites

- An AWS account with billing enabled
- An IAM user with programmatic access
- Access Key ID and Secret Access Key for that user

## IAM User Permissions

Your IAM user needs these permissions:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:*",
        "ecr:*",
        "ecs:*",
        "elasticloadbalancing:*",
        "autoscaling:*",
        "codedeploy:*",
        "cloudwatch:*",
        "logs:*",
        "iam:*",
        "sns:*",
        "sns:*"
      ],
      "Resource": "*"
    }
  ]
}
```

For production, use more restrictive policies. This is for learning/testing.

## Configure AWS CLI

```bash
# Create/update profile named "bluegreen"
aws configure --profile bluegreen

# When prompted:
# AWS Access Key ID: [your-access-key-id]
# AWS Secret Access Key: [your-secret-access-key]
# Default region name: us-east-2
# Default output format: json
```

**Verify it works:**
```bash
aws sts get-caller-identity --profile bluegreen
# Shows your AWS account ID and ARN
```

## AWS Resources Created

The deploy script creates these resources:

| Resource | Quantity | Purpose |
|----------|----------|---------|
| VPC | 1 | Network isolation |
| Subnets | 2 | Availability zones |
| Internet Gateway | 1 | Public internet access |
| Route Tables | 2 | Network routing |
| Security Groups | 2 | Firewall rules |
| ECR Repository | 1 | Docker image storage |
| ECS Cluster | 1 | Container orchestration |
| ECS Service | 1 | Service definition |
| ECS Task Definition | 1 | Task specification |
| Application Load Balancer | 1 | Traffic distribution |
| Target Groups | 2 | Blue & Green environments |
| Listeners | 2 | ALB routes |
| CodeDeploy App | 1 | Blue-green orchestration |
| CodeDeploy Group | 1 | Deployment configuration |
| IAM Roles | 3 | ECS exec, CodeDeploy, GitHub |
| IAM Policies | 3 | Permission grants |
| CloudWatch Log Group | 1 | Application logs |
| CloudWatch Alarms | 5 | Monitoring & alerting |
| SNS Topic | 1 | Alarm notifications |
| GitHub OIDC Provider | 1 | Keyless authentication |
| **Total** | **36** | |

## Understanding the Architecture

### ECS Fargate

Runs Docker containers without managing servers.

```
ECS Cluster (bluegreen-cluster)
├── ECS Service (bluegreen-service)
│   ├── Blue Environment (Task 1)
│   │   └── Container: app:latest on port 8000
│   └── Green Environment (Task 2)
│       └── Container: app:latest on port 8001
└── Task Definition (bluegreen-task)
    └── Container spec, CPU/memory, logs, etc.
```

### Application Load Balancer

Routes traffic to the two environments:

```
Production Traffic (port 80)
├── Health Check: /health every 5s
└── Routes to → Active environment (Blue or Green)

Test Traffic (port 9000)
├── Health Check: /health every 5s
└── Routes to → Standby environment (Green or Blue)
```

### CodeDeploy

Orchestrates the blue-green swap:

1. Launches new version on Green
2. Waits for health checks to pass
3. Shifts production traffic to Green
4. Blue becomes the new standby
5. If health checks fail, automatically rolls back

### CloudWatch

Monitors everything:

- **Logs:** `/ecs/bluegreen` (all container logs)
- **Alarms:**
  - CPU usage > 80%
  - Latency > 1000ms
  - 5xx errors > 5%
  - No healthy targets in ALB
  - Application error lines > 10/min

## Cost Estimation

**Monthly cost (approximate):**
- ECS Fargate: $14-18
- Application Load Balancer: $16-18
- Data transfer: minimal
- **Total: $32-41/month**

**When stopped (after `./deploy.sh --destroy`):**
- Cost: $0

## AWS Region

This project is configured for **us-east-2 (Ohio)**.

To change regions:

1. Edit `terraform/terraform.tfvars`:
   ```hcl
   aws_region = "us-east-2"  # Change to your region
   ```

2. Update `.github/workflows/deploy.yml` line 17:
   ```yaml
   AWS_REGION: us-east-2  # Change to your region
   ```

3. Update AWS CLI profile:
   ```bash
   aws configure --profile bluegreen
   # Set region to your chosen region
   ```

## Verifying AWS Setup

```bash
# Check AWS credentials work
aws sts get-caller-identity --profile bluegreen

# Check you can create ECR repos
aws ecr describe-repositories --region us-east-2 --profile bluegreen

# Check you can create IAM roles
aws iam list-roles --profile bluegreen | head -20

# Check CloudWatch access
aws logs describe-log-groups --region us-east-2 --profile bluegreen
```

## Troubleshooting AWS Setup

**"UnauthorizedOperation" errors:**
- Check IAM user has the required permissions
- Verify AWS profile is configured correctly
- Run `aws sts get-caller-identity --profile bluegreen`

**"NoCredentialsError":**
- Run `aws configure --profile bluegreen`
- Verify your Access Key ID and Secret are correct

**"InvalidParameterException" for region:**
- Verify region is valid (us-east-2, us-west-1, eu-west-1, etc.)
- Check both deploy.sh and terraform are using same region

## Next Steps

- Run [02-quick-start.md](02-quick-start.md) to deploy
- Or read [05-terraform-customization.md](05-terraform-customization.md) for customization
