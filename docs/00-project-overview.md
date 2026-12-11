# Blue-Green Deployment Project Overview

## What This Project Is

A complete, production-ready blue-green deployment system for a Python FastAPI application running on AWS ECS Fargate with GitHub Actions CI/CD integration.

This project demonstrates:
- **Zero-downtime deployments** using blue-green traffic switching
- **Automatic rollback** if the new version fails health checks
- **Infrastructure as Code** using Terraform
- **CI/CD integration** with GitHub Actions
- **Keyless authentication** using GitHub OIDC (or static credentials as fallback)
- **Comprehensive monitoring** with CloudWatch alarms and dashboards
- **Automated testing** before deployment

## Architecture Overview

```
┌─────────────────────────────────────────────────────────┐
│                    GitHub Repository                     │
│  ┌─────────────────────────────────────────────────┐    │
│  │   FastAPI Application (Python)                   │    │
│  │   - /health endpoint                             │    │
│  │   - /metrics endpoint                            │    │
│  │   - Demo endpoints (/api/slow, /api/error)       │    │
│  └─────────────────────────────────────────────────┘    │
│  ┌─────────────────────────────────────────────────┐    │
│  │   .github/workflows/deploy.yml (CI/CD Pipeline)  │    │
│  │   - Run tests on all branches                    │    │
│  │   - Build & push to ECR                          │    │
│  │   - Deploy via CodeDeploy                        │    │
│  └─────────────────────────────────────────────────┘    │
│  ┌─────────────────────────────────────────────────┐    │
│  │   Terraform Infrastructure Code                  │    │
│  │   - VPC & networking                             │    │
│  │   - ECS Fargate cluster                          │    │
│  │   - Application Load Balancer                    │    │
│  │   - CodeDeploy for blue-green switching          │    │
│  │   - CloudWatch monitoring & alarms               │    │
│  └─────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────┐
│                     AWS Account                          │
│  ┌────────────────────────────────────────────────┐    │
│  │  ECR (Elastic Container Registry)               │    │
│  │  - Stores Docker images                         │    │
│  └────────────────────────────────────────────────┘    │
│  ┌────────────────────────────────────────────────┐    │
│  │  ECS Fargate Cluster                            │    │
│  │  ┌──────────────────┐  ┌──────────────────┐    │    │
│  │  │   Blue Env       │  │   Green Env      │    │    │
│  │  │   (Production)   │  │   (Staging)      │    │    │
│  │  │   Port 8000      │  │   Port 8001      │    │    │
│  │  └──────────────────┘  └──────────────────┘    │    │
│  └────────────────────────────────────────────────┘    │
│  ┌────────────────────────────────────────────────┐    │
│  │  Application Load Balancer (ALB)                │    │
│  │  - Routes production traffic (port 80)          │    │
│  │  - Routes test traffic (port 9000)              │    │
│  │  - Health checks on /health                     │    │
│  └────────────────────────────────────────────────┘    │
│  ┌────────────────────────────────────────────────┐    │
│  │  CodeDeploy                                     │    │
│  │  - Orchestrates blue-green swap                 │    │
│  │  - Performs validation                          │    │
│  │  - Auto-rollback on failure                     │    │
│  └────────────────────────────────────────────────┘    │
│  ┌────────────────────────────────────────────────┐    │
│  │  CloudWatch                                     │    │
│  │  - Logs: /ecs/bluegreen                         │    │
│  │  - 5+ alarms (CPU, latency, errors, etc)        │    │
│  │  - Custom dashboard: bluegreen-overview         │    │
│  └────────────────────────────────────────────────┘    │
│  ┌────────────────────────────────────────────────┐    │
│  │  IAM & OIDC                                     │    │
│  │  - GitHub OIDC provider (keyless auth)          │    │
│  │  - Roles for GitHub Actions                     │    │
│  │  - Roles for ECS execution                      │    │
│  │  - Roles for CodeDeploy                         │    │
│  └────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────┘
```

## Deployment Flow

```
1. Developer pushes code to GitHub (main branch)
   ↓
2. GitHub Actions triggered
   ├── Run pytest tests
   ├── Build Docker image
   ├── Push to ECR
   └── Trigger CodeDeploy
   ↓
3. CodeDeploy orchestrates blue-green swap
   ├── Launch new version on green environment
   ├── Run health checks
   ├── If healthy: shift traffic from blue → green
   ├── If unhealthy: rollback automatically
   └── Old environment becomes standby
   ↓
4. CloudWatch monitors the live environment
   ├── Alarms fire if CPU > 80%
   ├── Alarms fire if latency > 1000ms
   ├── Alarms fire if error rate > 5%
   └── All logs streamed to CloudWatch Logs
   ↓
5. Next deployment repeats from step 1
```

## Blue-Green Deployment Mechanics

**Blue Environment (Production):**
- Currently serving production traffic (port 80 via ALB)
- Running the previous stable version
- One of two ECS task replicas

**Green Environment (Staging):**
- Serving test traffic only (port 9000 via ALB)
- Receiving updates from latest deployment
- Other ECS task replica

**When you deploy:**
1. New version launches on Green
2. ALB health checks verify Green is healthy
3. If healthy: ALB switches prod traffic (port 80) → Green
4. Blue becomes the new standby for next deployment
5. If unhealthy: Blue keeps serving, Green is replaced

**Result:** Zero downtime, automatic rollback on failure.

## 36 AWS Resources Created

By running `./deploy.sh`, this project creates:

- **Networking (5):** VPC, 2 Public Subnets, Internet Gateway, Route Tables
- **Compute (5):** ECR Repository, ECS Cluster, ECS Service, ECS Task Definition, CodeDeploy App
- **Load Balancing (4):** ALB, 2 Target Groups (Blue/Green), 2 Listeners
- **Security (6):** 2 Security Groups, 3 IAM Roles, 1 GitHub OIDC Provider
- **Monitoring (11):** CloudWatch Log Group, Dashboard, 5 Alarms, SNS Topic

## Key Features

✅ **Zero Downtime:** Blue-green switching with no interruption  
✅ **Automatic Rollback:** Failed deployments roll back automatically  
✅ **Infrastructure as Code:** Entire AWS setup defined in Terraform  
✅ **Keyless Auth:** GitHub OIDC (no long-lived AWS keys in GitHub)  
✅ **Full CI/CD:** Automated tests → build → deploy → verify  
✅ **Production Monitoring:** CloudWatch alarms, logs, dashboard  
✅ **Easy Customization:** All values in terraform variables  
✅ **Cost Conscious:** ~$32-41/month running  
✅ **Safe to Re-run:** Terraform only changes what drifted  

## Next Steps

- **New to this project?** Start with [01-prerequisites.md](01-prerequisites.md)
- **Want to deploy immediately?** Jump to [02-quick-start.md](02-quick-start.md)
- **Need detailed setup?** Read [04-aws-setup.md](04-aws-setup.md)
- **Experiencing issues?** Check [08-troubleshooting.md](08-troubleshooting.md)
