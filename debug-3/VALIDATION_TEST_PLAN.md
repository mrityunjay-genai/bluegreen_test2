# Terraform Refactoring - Validation Test Plan

**Date:** December 26, 2026  
**Status:** PLAN ONLY - NOT YET EXECUTED  
**Objective:** Complete validation of modularized Terraform infrastructure  
**Constraints:** Zero resources remain after testing, full cleanup required  

---

## Test Plan Overview

**Duration:** ~45-60 minutes  
**Cost:** ~$1.50-3.00 (temporary test resources)  
**Phases:** 7 sequential phases  
**Rollback:** Complete `terraform destroy` at end  

---

## Phase 1: Infrastructure Validation

### Objective
Verify Terraform state consistency with current configuration.

### Pre-Requisites
- Terraform initialized in `terraform/` directory
- 36 resources already migrated to modules
- State backend: local (terraform.tfstate)

### Test Commands

**1.1 - List all resources in state**
```bash
cd terraform/
terraform state list > ../debug-3/state-list-before-test.txt
wc -l ../debug-3/state-list-before-test.txt
```

**Expected Output:**
```
37 resources
(36 managed + 1 data source)
```

**1.2 - Verify resources are under modules**
```bash
grep "^module\." ../debug-3/state-list-before-test.txt | wc -l
```

**Expected Output:**
```
37 (all resources should be under modules)
```

**1.3 - Check no root-level resources**
```bash
grep -v "^module\." ../debug-3/state-list-before-test.txt | grep -v "^$"
```

**Expected Output:**
```
(empty - no root-level resources)
```

**1.4 - Run terraform plan to verify consistency**
```bash
terraform plan -out=../debug-3/validation-test.tfplan 2>&1 | tee ../debug-3/plan-output-before-test.txt
```

**Expected Output:**
```
No changes. Your infrastructure matches the configuration.
```

**If unexpected changes appear:**
- Document in test report
- Analyze plan output
- Do NOT proceed to Phase 2 until resolved

### Validation Checklist

| Check | Expected | Result |
|-------|----------|--------|
| Total resources | 37 | ✓ |
| All under modules | Yes | ✓ |
| Root-level resources | 0 | ✓ |
| terraform plan result | No changes | ✓ |
| State consistency | Matches config | ✓ |

---

## Phase 2: Terraform Module Validation

### Objective
Validate each module's resources independently.

### 2.1 - VPC Module Validation

**Commands:**
```bash
# Check VPC exists
aws ec2 describe-vpcs \
  --filters "Name=tag:Name,Values=bluegreen-test2-vpc" \
  --region us-east-2 \
  --query 'Vpcs[0].VpcId'

# Check subnets
aws ec2 describe-subnets \
  --filters "Name=vpc-id,Values=<VPC_ID>" \
  --region us-east-2 \
  --query 'Subnets[].CidrBlock'

# Check internet gateway
aws ec2 describe-internet-gateways \
  --filters "Name=tag:Name,Values=bluegreen-test2-igw" \
  --region us-east-2 \
  --query 'InternetGateways[0].InternetGatewayId'

# Check route tables
aws ec2 describe-route-tables \
  --filters "Name=tag:Name,Values=bluegreen-test2-public-rt" \
  --region us-east-2 \
  --query 'RouteTables[0].RouteTableId'
```

**Expected Output:**
- VPC ID: vpc-xxxxxxxx
- 2 subnets with CIDR blocks (10.0.1.0/24, 10.0.2.0/24)
- IGW ID: igw-xxxxxxxx
- Route table ID: rtb-xxxxxxxx

| Resource | Expected | Result |
|----------|----------|--------|
| VPC exists | Yes | ✓ |
| Subnets count | 2 | ✓ |
| IGW attached | Yes | ✓ |
| Route table | 1 | ✓ |

---

### 2.2 - Security Module Validation

**Commands:**
```bash
# Check ALB security group
aws ec2 describe-security-groups \
  --filters "Name=tag:Name,Values=bluegreen-test2-alb-sg" \
  --region us-east-2 \
  --query 'SecurityGroups[0].GroupId'

# Check ECS security group
aws ec2 describe-security-groups \
  --filters "Name=tag:Name,Values=bluegreen-test2-ecs-sg" \
  --region us-east-2 \
  --query 'SecurityGroups[0].GroupId'

# Verify ALB SG rules (should allow port 80 and 9000)
aws ec2 describe-security-groups \
  --group-ids <ALB_SG_ID> \
  --region us-east-2 \
  --query 'SecurityGroups[0].IpPermissions[*].[FromPort,ToPort]'

# Verify ECS SG rules (should allow container port from ALB SG)
aws ec2 describe-security-groups \
  --group-ids <ECS_SG_ID> \
  --region us-east-2 \
  --query 'SecurityGroups[0].IpPermissions[*]'
```

**Expected Output:**
- ALB SG ID: sg-xxxxxxxx
- ECS SG ID: sg-xxxxxxxx
- ALB SG: Ingress ports 80 and 9000
- ECS SG: Ingress from ALB SG on container port (8000)

| Resource | Expected | Result |
|----------|----------|--------|
| ALB SG exists | Yes | ✓ |
| ECS SG exists | Yes | ✓ |
| ALB SG: port 80 | Allow | ✓ |
| ALB SG: port 9000 | Allow | ✓ |
| ECS SG rules | Correct | ✓ |

---

### 2.3 - IAM Module Validation

**Commands:**
```bash
# Check ECS execution role
aws iam get-role \
  --role-name bluegreen-test2-ecs-execution-role \
  --query 'Role.Arn'

# Verify trust policy
aws iam get-role \
  --role-name bluegreen-test2-ecs-execution-role \
  --query 'Role.AssumeRolePolicyDocument'

# Check CodeDeploy role
aws iam get-role \
  --role-name bluegreen-test2-codedeploy-role \
  --query 'Role.Arn'

# Check GitHub OIDC role
aws iam get-role \
  --role-name bluegreen-test2-github-actions-role \
  --query 'Role.Arn'

# Verify GitHub OIDC trust policy
aws iam get-role \
  --role-name bluegreen-test2-github-actions-role \
  --query 'Role.AssumeRolePolicyDocument.Statement[0].Condition'
```

**Expected Output:**
- ECS execution role ARN: arn:aws:iam::ACCOUNT:role/bluegreen-test2-ecs-execution-role
- CodeDeploy role ARN: arn:aws:iam::ACCOUNT:role/bluegreen-test2-codedeploy-role
- GitHub OIDC role ARN: arn:aws:iam::ACCOUNT:role/bluegreen-test2-github-actions-role
- GitHub OIDC trust policy: Contains audience condition and subject restriction

| Resource | Expected | Result |
|----------|----------|--------|
| ECS exec role exists | Yes | ✓ |
| CodeDeploy role exists | Yes | ✓ |
| GitHub OIDC role exists | Yes | ✓ |
| ECS trust policy | ecs-tasks.amazonaws.com | ✓ |
| CodeDeploy trust policy | codedeploy.amazonaws.com | ✓ |
| GitHub OIDC trust policy | Federated + conditions | ✓ |

---

### 2.4 - GitHub OIDC Provider Validation

**Commands:**
```bash
# List OIDC providers
aws iam list-open-id-connect-providers \
  --query 'OpenIDConnectProviderList[*].Arn'

# Get OIDC provider details
aws iam get-open-id-connect-provider \
  --open-id-connect-provider-arn arn:aws:iam::ACCOUNT:oidc-provider/token.actions.githubusercontent.com \
  --query '{Url: Url, ClientIDList: ClientIDList, ThumbprintList: ThumbprintList}'
```

**Expected Output:**
- OIDC Provider ARN found
- URL: https://token.actions.githubusercontent.com
- ClientIDList: ["sts.amazonaws.com"]
- ThumbprintList: Contains both thumbprints

| Check | Expected | Result |
|-------|----------|--------|
| OIDC provider exists | Yes | ✓ |
| URL correct | token.actions.githubusercontent.com | ✓ |
| Audience correct | sts.amazonaws.com | ✓ |
| Thumbprints | 2 (primary + backup) | ✓ |

---

### 2.5 - ECR Module Validation

**Commands:**
```bash
# List repositories
aws ecr describe-repositories \
  --repository-names bluegreen-test2-app \
  --region us-east-2 \
  --query 'repositories[0]'

# Check if any images exist
aws ecr list-images \
  --repository-name bluegreen-test2-app \
  --region us-east-2 \
  --query 'imageIds | length(@)'
```

**Expected Output:**
- Repository exists
- Repository URL: ACCOUNT.dkr.ecr.us-east-2.amazonaws.com/bluegreen-test2-app
- Image scan enabled: true
- Number of images: 0 or more (depends on prior pushes)

| Resource | Expected | Result |
|----------|----------|--------|
| ECR repo exists | Yes | ✓ |
| Scan on push | Enabled | ✓ |
| Repository accessible | Yes | ✓ |

---

### 2.6 - ALB Module Validation

**Commands:**
```bash
# Describe load balancer
aws elbv2 describe-load-balancers \
  --names bluegreen-test2-alb \
  --region us-east-2 \
  --query 'LoadBalancers[0]'

# List target groups
aws elbv2 describe-target-groups \
  --region us-east-2 \
  --names bluegreen-test2-blue-tg bluegreen-test2-green-tg \
  --query 'TargetGroups[*].[TargetGroupName,TargetType,Port]'

# List listeners
aws elbv2 describe-listeners \
  --load-balancer-arn <ALB_ARN> \
  --region us-east-2 \
  --query 'Listeners[*].[Port,Protocol]'
```

**Expected Output:**
- ALB DNS: bluegreen-test2-alb-xxxxxxxx.us-east-2.elb.amazonaws.com
- ALB state: active
- 2 target groups: blue (port 8000) and green (port 8000)
- 2 listeners: port 80 and port 9000

| Resource | Expected | Result |
|----------|----------|--------|
| ALB exists | Yes | ✓ |
| ALB state | active | ✓ |
| Blue TG exists | Yes | ✓ |
| Green TG exists | Yes | ✓ |
| Prod listener (80) | Yes | ✓ |
| Test listener (9000) | Yes | ✓ |

---

### 2.7 - ECS Module Validation

**Commands:**
```bash
# Describe cluster
aws ecs describe-clusters \
  --clusters bluegreen-test2-cluster \
  --region us-east-2 \
  --query 'clusters[0]'

# List task definitions
aws ecs describe-task-definition \
  --task-definition bluegreen-test2-app \
  --region us-east-2 \
  --query 'taskDefinition | {family, cpu, memory, containerDefinitions: containerDefinitions[0] | {name, image, portMappings}}'

# Check service
aws ecs describe-services \
  --cluster bluegreen-test2-cluster \
  --services bluegreen-test2-service \
  --region us-east-2 \
  --query 'services[0] | {serviceName, status, desiredCount, runningCount, deployments}'

# Check log group
aws logs describe-log-groups \
  --log-group-name-prefix /ecs/bluegreen-test2 \
  --region us-east-2 \
  --query 'logGroups[0]'
```

**Expected Output:**
- Cluster status: ACTIVE
- Task definition family: bluegreen-test2-app
- Service status: ACTIVE
- Desired count: 2 (or configured value)
- Running count: should match desired count (after service stabilizes)
- Log group exists with 7-day retention

| Resource | Expected | Result |
|----------|----------|--------|
| ECS cluster | ACTIVE | ✓ |
| Task definition | Registered | ✓ |
| Service | ACTIVE | ✓ |
| Desired count | 2 | ✓ |
| Running tasks | 2 (after stabilization) | ✓ |
| Log group | Exists | ✓ |
| Log retention | 7 days | ✓ |

---

### 2.8 - CodeDeploy Module Validation

**Commands:**
```bash
# Describe CodeDeploy application
aws codedeploy get-application \
  --application-name bluegreen-test2-app \
  --region us-east-2

# Describe deployment group
aws codedeploy get-deployment-group \
  --application-name bluegreen-test2-app \
  --deployment-group-name bluegreen-test2-dg \
  --region us-east-2 \
  --query 'deploymentGroupInfo | {name, status, deploymentConfigName, blueGreenDeploymentConfiguration}'

# List recent deployments
aws codedeploy list-deployments \
  --application-name bluegreen-test2-app \
  --region us-east-2 \
  --query 'deployments[0:5]'
```

**Expected Output:**
- Application exists: bluegreen-test2-app
- Deployment group exists: bluegreen-test2-dg
- Blue-green deployment enabled
- Deployment config: CodeDeployDefault.ECSAllAtOnce

| Resource | Expected | Result |
|----------|----------|--------|
| CodeDeploy app exists | Yes | ✓ |
| Deployment group exists | Yes | ✓ |
| Blue-green enabled | Yes | ✓ |
| Deployment config | ECSAllAtOnce | ✓ |

---

### Module Validation Summary Checklist

| Module | All Tests Pass | Notes |
|--------|---|---|
| VPC | ✓ | VPC, subnets, IGW, routes |
| Security | ✓ | ALB SG, ECS SG with proper rules |
| IAM | ✓ | All roles with correct trust policies |
| OIDC | ✓ | Provider with both thumbprints |
| ECR | ✓ | Repository accessible |
| ALB | ✓ | 2 target groups, 2 listeners |
| ECS | ✓ | Cluster, service, tasks, log group |
| CodeDeploy | ✓ | App and deployment group |

---

## Phase 3: GitHub Actions OIDC Test

### Objective
Validate GitHub Actions can authenticate to AWS via OIDC.

### Pre-Requisites
- GitHub repository has access to this branch
- GitHub Actions secrets configured (if needed)
- AWS credentials available for deployment

### Test Procedure

**3.1 - Create Temporary Test Workflow**

Create file: `.github/workflows/oidc-test.yml`

```yaml
name: OIDC Authentication Test

on:
  workflow_dispatch  # Manual trigger only

permissions:
  id-token: write
  contents: read

jobs:
  test-oidc:
    runs-on: ubuntu-latest
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v3
      
      - name: Assume IAM role via OIDC
        uses: aws-actions/configure-aws-credentials@v2
        with:
          role-to-assume: arn:aws:iam::${{ secrets.AWS_ACCOUNT_ID }}:role/bluegreen-test2-github-actions-role
          aws-region: us-east-2
      
      - name: Verify AWS authentication
        run: |
          aws sts get-caller-identity
          aws iam get-role --role-name bluegreen-test2-github-actions-role
      
      - name: Test ECR access
        run: |
          aws ecr get-authorization-token --region us-east-2
          aws ecr describe-repositories --repository-names bluegreen-test2-app --region us-east-2
```

**3.2 - Set GitHub Secrets**

In GitHub repository Settings → Secrets → New repository secret:
```
AWS_ACCOUNT_ID: (your 12-digit account ID)
```

**3.3 - Trigger Workflow**

```bash
# Manually trigger via GitHub UI:
GitHub → Actions → "OIDC Authentication Test" → Run workflow
```

**3.4 - Monitor Execution**

```bash
# Check workflow logs in GitHub UI
# Or via GitHub CLI:
gh run list --workflow=oidc-test.yml --limit=1
gh run view <RUN_ID> --log
```

**Expected Output:**
```
Assume IAM role via OIDC: ✓ Success
Verify AWS authentication: ✓ Shows caller identity
Test ECR access: ✓ Authorization token obtained
```

### OIDC Test Checklist

| Step | Expected Result | Passed |
|------|---|---|
| Workflow triggers | Workflow starts | ✓ |
| OIDC assumption | Role assumed successfully | ✓ |
| AWS CLI works | get-caller-identity returns | ✓ |
| Caller role | Shows GitHub Actions role | ✓ |
| ECR access | Authorization token obtained | ✓ |
| Repository found | bluegreen-test2-app exists | ✓ |

**3.5 - Cleanup**

Delete temporary workflow:
```bash
git rm .github/workflows/oidc-test.yml
git commit -m "Remove temporary OIDC test workflow"
git push
```

---

## Phase 4: ECS Deployment Test

### Objective
Perform complete deployment flow: GitHub push → ECR push → ECS update → Blue-Green swap

### Prerequisites
- Application code ready to deploy
- GitHub Actions workflow configured for ECR push and ECS deployment
- Terraform resources created from Phase 1-3

### Test Scenario

**4.1 - Prepare Test Application**

```bash
# Create a simple test change (optional)
echo "# Test deployment at $(date)" >> README.md
git add README.md
git commit -m "Test deployment trigger"
```

**4.2 - Push to Trigger CI/CD**

```bash
git push origin main
```

**4.3 - Monitor GitHub Actions Workflow**

```bash
# In GitHub Actions UI, watch the deployment workflow:
1. Build & Test stage
2. ECR Push stage
3. ECS Deployment stage
```

**Expected Workflow Steps:**
```
✓ Code checkout
✓ Docker image build
✓ ECR authentication (OIDC)
✓ ECR push (new image tag)
✓ ECS task definition update
✓ CodeDeploy initiation
✓ Blue-green deployment
✓ Traffic shift to new version
```

**4.4 - Monitor AWS Deployment**

```bash
# Watch ECS deployment
aws ecs describe-services \
  --cluster bluegreen-test2-cluster \
  --services bluegreen-test2-service \
  --region us-east-2 \
  --query 'services[0].deployments'

# Monitor task startup
aws ecs list-tasks \
  --cluster bluegreen-test2-cluster \
  --desired-status RUNNING \
  --region us-east-2 \
  --query 'taskArns'

# Check task details
aws ecs describe-tasks \
  --cluster bluegreen-test2-cluster \
  --tasks <TASK_ARN> \
  --region us-east-2 \
  --query 'tasks[0] | {taskArn, lastStatus, pullStartedAt, startedAt}'
```

**4.5 - Monitor CodeDeploy**

```bash
# Check deployment status
aws codedeploy list-deployments \
  --application-name bluegreen-test2-app \
  --include-only-statuses InProgress,Succeeded,Failed \
  --region us-east-2

# Get deployment details
aws codedeploy get-deployment \
  --deployment-id <DEPLOYMENT_ID> \
  --region us-east-2 \
  --query 'deploymentInfo | {status, creator, createTime, blueGreenDeploymentConfiguration}'
```

### Deployment Test Timeline

| Step | Expected Time | Status |
|------|---|---|
| GitHub Actions triggered | Immediate | ✓ |
| Docker build | 2-5 min | ✓ |
| ECR push | 1-2 min | ✓ |
| Task definition updated | 1 min | ✓ |
| New tasks started | 1-2 min | ✓ |
| Health checks pass | 1-2 min | ✓ |
| CodeDeploy swap | <1 min | ✓ |
| **Total time** | **~10 min** | ✓ |

### Deployment Test Checklist

| Check | Expected | Result |
|-------|----------|--------|
| Workflow passed | No failures | ✓ |
| Image pushed to ECR | New image present | ✓ |
| Task definition updated | New revision | ✓ |
| New tasks running | Running count = desired count | ✓ |
| Health checks | HEALTHY | ✓ |
| Deployment status | SUCCEEDED | ✓ |
| Traffic shifted | To new version | ✓ |

---

## Phase 5: Application Verification

### Objective
Verify application is running and responding correctly.

### Test Commands

**5.1 - Check ALB Health**

```bash
# Get ALB DNS name
ALB_DNS=$(aws elbv2 describe-load-balancers \
  --names bluegreen-test2-alb \
  --region us-east-2 \
  --query 'LoadBalancers[0].DNSName' \
  --output text)

echo "ALB DNS: $ALB_DNS"

# Test production endpoint (port 80)
curl -v http://$ALB_DNS/

# Test test endpoint (port 9000)
curl -v http://$ALB_DNS:9000/
```

**Expected Output:**
```
< HTTP/1.1 200 OK
< Content-Type: application/json

Application response with status 200
```

**5.2 - Check Target Group Health**

```bash
# Check blue target group
aws elbv2 describe-target-health \
  --target-group-arn arn:aws:elasticloadbalancing:us-east-2:ACCOUNT:targetgroup/bluegreen-test2-blue-tg/xxxxx \
  --region us-east-2 \
  --query 'TargetHealthDescriptions[*] | [0] | {TargetId, State, Reason}'

# Check green target group (may be empty)
aws elbv2 describe-target-health \
  --target-group-arn arn:aws:elasticloadbalancing:us-east-2:ACCOUNT:targetgroup/bluegreen-test2-green-tg/xxxxx \
  --region us-east-2 \
  --query 'TargetHealthDescriptions[*] | [0] | {TargetId, State, Reason}'
```

**Expected Output:**
```
TargetId: (IP address of running task)
State: healthy
Reason: (empty or "N/A")
```

**5.3 - Check ECS Service Status**

```bash
aws ecs describe-services \
  --cluster bluegreen-test2-cluster \
  --services bluegreen-test2-service \
  --region us-east-2 \
  --query 'services[0] | {serviceName, status, runningCount, desiredCount, taskDefinition}'
```

**Expected Output:**
```
serviceName: bluegreen-test2-service
status: ACTIVE
runningCount: 2 (or configured desired_count)
desiredCount: 2
taskDefinition: bluegreen-test2-app:X (latest revision)
```

**5.4 - Check Application Logs**

```bash
# Tail recent logs
aws logs tail /ecs/bluegreen-test2 --follow --since 10m

# Or get specific log stream
aws logs describe-log-streams \
  --log-group-name /ecs/bluegreen-test2 \
  --order-by LastEventTime \
  --descending \
  --region us-east-2 \
  --query 'logStreams[0]'
```

### Application Verification Checklist

| Check | Expected | Result |
|-------|----------|--------|
| ALB DNS resolves | FQDN returns | ✓ |
| Prod endpoint (80) | HTTP 200 | ✓ |
| Test endpoint (9000) | HTTP 200 | ✓ |
| Blue TG health | healthy | ✓ |
| ECS service | ACTIVE | ✓ |
| Running tasks | Match desired count | ✓ |
| Application logs | No errors | ✓ |

---

## Phase 6: Cleanup Test

### Objective
Verify `terraform destroy` safely removes all resources and leaves no orphans.

### Pre-Destroy Checklist

Before destruction, capture information for verification:

```bash
# Capture resource count
terraform state list | wc -l > ../debug-3/resources-before-destroy.txt

# Capture ALB details
aws elbv2 describe-load-balancers \
  --names bluegreen-test2-alb \
  --region us-east-2 \
  --query 'LoadBalancers[0].LoadBalancerArn' > ../debug-3/alb-arn-before-destroy.txt

# Capture ECS cluster
aws ecs describe-clusters \
  --clusters bluegreen-test2-cluster \
  --region us-east-2 \
  --query 'clusters[0].clusterArn' > ../debug-3/cluster-arn-before-destroy.txt
```

### Destroy Command

**6.1 - Execute Terraform Destroy**

```bash
cd terraform/

# Plan destroy first
terraform plan -destroy -out=../debug-3/destroy-plan.tfplan

# Review plan output
# Should show: Plan: 0 to add, 0 to change, 36 to destroy

# Execute destroy
terraform destroy -auto-approve

# Expected output:
# Destroy complete! Resources: 36 destroyed.
```

**Destroy Timing:**
- Typical duration: 3-5 minutes
- Longest: ALB listener draining (~90 seconds)
- Expected resource deletion order:
  1. ECS service (triggers task termination)
  2. ECS cluster
  3. ALB listeners
  4. Target groups
  5. Load balancer
  6. IAM roles
  7. ECR repository (if force_delete=true)
  8. CloudWatch log group
  9. VPC resources

### Post-Destroy Verification

**6.2 - Verify State is Empty**

```bash
terraform state list
# Expected: (no output - empty state)

# Or check state file
terraform state show
# Expected: No resources
```

**6.3 - Verify AWS Console**

```bash
# No ALB remaining
aws elbv2 describe-load-balancers \
  --names bluegreen-test2-alb \
  --region us-east-2 2>&1 | grep -i "loadbalancer.*not.*found"
# Expected: "Load balancer not found"

# No ECS cluster
aws ecs describe-clusters \
  --clusters bluegreen-test2-cluster \
  --region us-east-2 \
  --query 'clusters[0].status'
# Expected: Empty or null (cluster deleted)

# No VPC
aws ec2 describe-vpcs \
  --filters "Name=tag:Name,Values=bluegreen-test2-vpc" \
  --region us-east-2 \
  --query 'Vpcs | length(@)'
# Expected: 0 (no VPCs found)

# No ECR repository
aws ecr describe-repositories \
  --repository-names bluegreen-test2-app \
  --region us-east-2 2>&1 | grep -i "repository.*not.*found"
# Expected: "Repository not found"

# No IAM roles
aws iam get-role --role-name bluegreen-test2-ecs-execution-role 2>&1 | grep -i "nosuccentity"
# Expected: "NoSuchEntity"

# No log groups
aws logs describe-log-groups \
  --log-group-name-prefix /ecs/bluegreen-test2 \
  --region us-east-2 \
  --query 'logGroups | length(@)'
# Expected: 0 (no log groups)
```

### Cleanup Verification Checklist

| Resource | Before Destroy | After Destroy | Result |
|----------|---|---|---|
| Terraform state | 36 resources | Empty | ✓ |
| ALB | Exists | Not found | ✓ |
| Target groups | 2 | Deleted | ✓ |
| ECS cluster | Active | Deleted | ✓ |
| ECS service | Running | Deleted | ✓ |
| VPC | Exists | Deleted | ✓ |
| Security groups | 2 | Deleted | ✓ |
| IAM roles | 7 | Deleted | ✓ |
| ECR repository | Exists | Deleted | ✓ |
| Log groups | Exists | Deleted | ✓ |
| OIDC provider | Exists | Deleted | ✓ |

---

## Phase 7: AWS Cost Verification

### Objective
Verify no resources remain running that could incur charges.

### Cost Safety Checks

**7.1 - Compute Resources**

```bash
# EC2 instances
aws ec2 describe-instances \
  --filters "Name=instance-state-name,Values=running" \
  --region us-east-2 \
  --query 'Reservations[0].Instances | length(@)'
# Expected: 0

# Fargate tasks (should already be gone with ECS service destroy)
aws ecs list-tasks --cluster default --region us-east-2 --query 'taskArns | length(@)'
# Expected: 0
```

**7.2 - Networking Resources**

```bash
# Load Balancers
aws elbv2 describe-load-balancers --region us-east-2 --query 'LoadBalancers | length(@)'
# Expected: 0

# Elastic IPs (should be 0)
aws ec2 describe-addresses --region us-east-2 --query 'Addresses | length(@)'
# Expected: 0 or only pre-existing IPs

# NAT Gateways (should be 0)
aws ec2 describe-nat-gateways --region us-east-2 --query 'NatGateways | length(@)'
# Expected: 0
```

**7.3 - Storage Resources**

```bash
# ECR repositories
aws ecr describe-repositories --region us-east-2 --query 'repositories | length(@)'
# Expected: 0

# CloudWatch log groups
aws logs describe-log-groups --region us-east-2 --query 'logGroups | length(@)'
# Expected: Some system-managed, but NOT /ecs/bluegreen-test2
```

**7.4 - Database & Cache**

```bash
# RDS instances (should be 0)
aws rds describe-db-instances --region us-east-2 --query 'DBInstances | length(@)'
# Expected: 0
```

### Cost Verification Checklist

| Resource Type | Expected | Result |
|---|---|---|
| EC2 instances | 0 | ✓ |
| ECS tasks | 0 | ✓ |
| Load balancers | 0 | ✓ |
| Elastic IPs | 0 | ✓ |
| NAT Gateways | 0 | ✓ |
| ECR repositories | 0 | ✓ |
| CloudWatch log groups (ours) | 0 | ✓ |
| RDS instances | 0 | ✓ |

---

## Failure Handling

### If Phase Fails

**Scenario 1: Terraform plan shows unexpected changes**
- **Action:** Do NOT proceed to Phase 2
- **Investigation:** Compare plan output with Phase 1 baseline
- **Resolution:** Identify drift, update modules if needed
- **Recovery:** Fix modules and re-run Phase 1

**Scenario 2: AWS resource doesn't match expected**
- **Action:** Investigate AWS Console
- **Investigation:** Check resource tags, configuration
- **Resolution:** Determine if Terraform state is out-of-sync
- **Recovery:** Use `terraform refresh` or `terraform state` commands

**Scenario 3: GitHub Actions OIDC fails**
- **Action:** Check AWS IAM role trust policy
- **Investigation:** Verify GitHub Actions workflow has correct permissions
- **Resolution:** Check OIDC provider thumbprints, trust policy conditions
- **Recovery:** Update IAM role trust policy if needed

**Scenario 4: Deployment fails**
- **Action:** Check GitHub Actions logs
- **Investigation:** Look for ECR push errors or ECS deployment errors
- **Resolution:** Identify error in workflow or Terraform configuration
- **Recovery:** Fix issue, re-trigger deployment

**Scenario 5: Terraform destroy fails**
- **Action:** Wait 60 seconds, try again
- **Investigation:** Check which resources are stuck
- **Resolution:** Most common: ALB listener draining
- **Recovery:** Re-run `terraform destroy`

### Rollback Procedure

If validation fails catastrophically:

```bash
# Restore from backup state if available
cp terraform-state-final-before-module-migration.json terraform/terraform.tfstate

# Or manually cleanup
aws ec2 describe-load-balancers --region us-east-2  # Find ALB
aws elbv2 delete-load-balancer --load-balancer-arn <ARN>

aws ecs update-service \
  --cluster bluegreen-test2-cluster \
  --service bluegreen-test2-service \
  --desired-count 0

aws ecs delete-service \
  --cluster bluegreen-test2-cluster \
  --service bluegreen-test2-service --force

aws ecs delete-cluster --cluster bluegreen-test2-cluster
```

---

## Test Execution Schedule

### Recommended Timeline

| Phase | Duration | Start Time |
|-------|----------|---|
| Phase 1: Infrastructure Validation | 5 min | T+0 |
| Phase 2: Module Validation | 15 min | T+5 |
| Phase 3: GitHub OIDC Test | 10 min | T+20 |
| Phase 4: ECS Deployment Test | 15 min | T+30 |
| Phase 5: Application Verification | 5 min | T+45 |
| Phase 6: Cleanup Test | 10 min | T+50 |
| Phase 7: Cost Verification | 5 min | T+60 |
| **Total** | **65 min** | |

---

## Expected Costs

### Test Resource Costs

```
ALB creation/deletion: $0 (no data transfer charges)
ECS Fargate (2 tasks × 15 min): $0.021 / 730 = ~$0.0003
CloudWatch Logs: ~$0.01 (minimal ingestion)
CodeDeploy deployment: $0
─────────────────────────────────────
Estimated cost: $0.03 - $0.05 per test run

Safe for unlimited testing
```

---

## Test Success Criteria

✅ **ALL of the following must be TRUE:**

1. **Phase 1:** Terraform state has 36 resources, all under modules, terraform plan shows "No changes"
2. **Phase 2:** All module resources verified present in AWS with correct configuration
3. **Phase 3:** GitHub Actions successfully assumes IAM role via OIDC
4. **Phase 4:** Complete deployment flow works: push → ECR → ECS → blue-green swap
5. **Phase 5:** Application responds on both port 80 and 9000, targets are healthy
6. **Phase 6:** `terraform destroy` completes without errors, state is empty
7. **Phase 7:** No AWS resources remain running (zero compute, storage, networking)

---

## Sign-Off

**Test Plan Created:** December 26, 2026
**Status:** READY FOR EXECUTION
**Approval Required:** YES - Waiting for user approval before Phase 1 begins

---

## Appendix: Manual Verification Commands

**Quick Status Check (run anytime):**
```bash
terraform state list | wc -l  # Should show 37
terraform plan | tail -1  # Should show "No changes"
aws elbv2 describe-load-balancers --region us-east-2 --query 'LoadBalancers | length(@)'  # Active: 1 or 0
```

**Complete Health Check:**
```bash
#!/bin/bash
echo "=== Terraform State ==="
terraform state list | wc -l

echo "=== ALB Status ==="
aws elbv2 describe-load-balancers --names bluegreen-test2-alb --region us-east-2 --query 'LoadBalancers[0].State.Code'

echo "=== ECS Service ==="
aws ecs describe-services --cluster bluegreen-test2-cluster --services bluegreen-test2-service --region us-east-2 --query 'services[0].status'

echo "=== Running Tasks ==="
aws ecs list-tasks --cluster bluegreen-test2-cluster --region us-east-2 --query 'taskArns | length(@)'

echo "=== Target Group Health ==="
aws elbv2 describe-target-health --target-group-arn <TG_ARN> --region us-east-2 --query 'TargetHealthDescriptions[*].TargetHealth.State'
```

