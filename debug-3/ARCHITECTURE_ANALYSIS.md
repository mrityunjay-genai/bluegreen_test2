# Blue-Green Deployment Architecture Analysis

## 1. OVERALL ARCHITECTURE

```
┌─────────────────────────────────────────────────────────────────────┐
│                      INTERNET (Public Users)                        │
└────────────────────────────┬────────────────────────────────────────┘
                             │ HTTP :80 (Production)
                             │ HTTP :9000 (Test)
                             ▼
                    ┌─────────────────┐
                    │   AWS ALB       │
                    │ (Load Balancer) │
                    │  Port 80, 9000  │
                    └────────┬────────┘
                             │
         ┌───────────────────┼───────────────────┐
         │                   │                   │
         ▼                   ▼                   ▼
    ┌─────────┐         ┌─────────┐         ┌─────────┐
    │  BLUE   │         │ GREEN   │         │CodeDeploy
    │Target   │         │Target   │         │Orchestrator
    │Group    │         │Group    │         │(Traffic Swap)
    │Port:8000│         │Port:8000│         │
    └────┬────┘         └────┬────┘         └─────────┘
         │                   │
         └───────┬───────────┘
                 │
         ┌───────▼─────────┐
         │  ECS Fargate    │
         │  Cluster        │
         │                 │
         │ [2 Tasks]       │  ◄── Current running version
         │                 │
         └─────────────────┘
                 │
         ┌───────▼─────────┐
         │   ECR Registry  │
         │                 │
         │  [Images]       │  ◄── Docker images
         │                 │
         └─────────────────┘
                 ▲
                 │ (Push)
         ┌───────┴──────────┐
         │  GitHub Actions  │
         │                  │
         │ [Test → Build]   │
         │ [Push Image]     │
         │ [Deploy]         │
         └──────────────────┘
                 ▲
                 │ (Trigger)
         ┌───────┴──────────┐
         │   Git Push       │
         │   (main branch)  │
         └──────────────────┘
```

### Component Layers

**Layer 1: Internet → ALB (Public)**
- Application Load Balancer
- 2 listeners: Port 80 (prod) + Port 9000 (test)
- Security Group: Allow 0.0.0.0/0 on 80, 9000

**Layer 2: ALB → Target Groups (Load Balancing)**
- Blue Target Group (currently handling :80 traffic)
- Green Target Group (currently handling :9000 traffic)
- Health checks: GET /health (must return 200)
- Deregistration delay: 10s (graceful shutdown)

**Layer 3: Target Groups → ECS Tasks (Compute)**
- ECS Fargate cluster
- 2 running tasks (Desired count: 2)
- Task definition: 256 CPU, 512 MB memory
- Container listens on port 8000
- Logs → CloudWatch

**Layer 4: ECS → ECR (Container Registry)**
- Private registry for Docker images
- Image scanning on push
- Force delete enabled (for testing)

**Layer 5: GitHub → ECR → ECS (Deployment Pipeline)**
- GitHub Actions triggers on push to main/test/dev
- OIDC authentication (no long-lived keys)
- Build → Push → Register Task Definition → CodeDeploy

---

## 2. TERRAFORM RESOURCE DEPENDENCY FLOW

```
┌─────────────────────────────────────────────────────────┐
│ LAYER 0: FOUNDATION (Always Created First)              │
├─────────────────────────────────────────────────────────┤
│  • aws_vpc.main                    (10.0.0.0/16)        │
│  • aws_internet_gateway.main       (Egress point)       │
│  • aws_availability_zones.available (Data source)       │
└─────────────────────────────────────────────────────────┘
                           │ depends_on
                           ▼
┌─────────────────────────────────────────────────────────┐
│ LAYER 1: NETWORKING                                      │
├─────────────────────────────────────────────────────────┤
│  • aws_subnet.public[0,1]          (2 AZs)              │
│  • aws_route_table.public          (0.0.0.0/0 → IGW)   │
│  • aws_route_table_association.*   (Subnet routes)      │
└─────────────────────────────────────────────────────────┘
                           │ depends_on
                           ▼
┌─────────────────────────────────────────────────────────┐
│ LAYER 2: SECURITY (Firewalls)                           │
├─────────────────────────────────────────────────────────┤
│  • aws_security_group.alb  (0.0.0.0/0 → 80, 9000)      │
│  • aws_security_group.ecs  (ALB sg → 8000)             │
└─────────────────────────────────────────────────────────┘
                           │ depends_on
                           ▼
┌─────────────────────────────────────────────────────────┐
│ LAYER 3: LOAD BALANCER                                  │
├─────────────────────────────────────────────────────────┤
│  • aws_lb.main             (ALB, internal=false)        │
│  • aws_lb_target_group.blue   (Port 8000, /health)    │
│  • aws_lb_target_group.green  (Port 8000, /health)    │
│  • aws_lb_listener.prod   (80 → blue TG, ignore_changes)
│  • aws_lb_listener.test   (9000 → green TG, ignore_changes)
└─────────────────────────────────────────────────────────┘
                           │ depends_on
                           ▼
┌─────────────────────────────────────────────────────────┐
│ LAYER 4: CONTAINER REGISTRY                            │
├─────────────────────────────────────────────────────────┤
│  • aws_ecr_repository.app  (force_delete=true)         │
│  • Image scanning on push                               │
└─────────────────────────────────────────────────────────┘
                           │ depends_on
                           ▼
┌─────────────────────────────────────────────────────────┐
│ LAYER 5: IAM ROLES & POLICIES                           │
├─────────────────────────────────────────────────────────┤
│  • aws_iam_role.ecs_execution (ECS → ECR, CloudWatch) │
│  • aws_iam_role.codedeploy (CodeDeploy → ECS, ALB)   │
│  • aws_iam_role.github_oidc (GitHub → AWS STS)       │
│  • aws_iam_openid_connect_provider.github (OIDC)      │
│  • aws_iam_role_policy_attachment.* (Managed policies)│
└─────────────────────────────────────────────────────────┘
                           │ depends_on
                           ▼
┌─────────────────────────────────────────────────────────┐
│ LAYER 6: COMPUTE & ORCHESTRATION                        │
├─────────────────────────────────────────────────────────┤
│  • aws_cloudwatch_log_group.app (/ecs/bluegreen-test2) │
│  • aws_ecs_cluster.main    (bluegreen-test2-cluster)   │
│  • aws_ecs_task_definition.app  (256 CPU, 512 MB)     │
│  • aws_ecs_service.app    (desired_count=2, ALB)      │
└─────────────────────────────────────────────────────────┘
                           │ depends_on
                           ▼
┌─────────────────────────────────────────────────────────┐
│ LAYER 7: DEPLOYMENT ORCHESTRATION                       │
├─────────────────────────────────────────────────────────┤
│  • aws_codedeploy_app.app                              │
│  • aws_codedeploy_deployment_group.app                 │
│    - Blue-Green configuration                           │
│    - Target group routing control                      │
│    - Automatic rollback on health check failure        │
└─────────────────────────────────────────────────────────┘
                           │ depends_on
                           ▼
┌─────────────────────────────────────────────────────────┐
│ LAYER 8: MONITORING & ALERTING (Optional)              │
├─────────────────────────────────────────────────────────┤
│  • aws_cloudwatch_dashboard.main  (Metrics visualization)
│  • aws_cloudwatch_metric_alarm.*  (5 alarms)           │
│  • aws_cloudwatch_log_metric_filter.errors  (Log-based)
│  • aws_sns_topic.alerts  (Email notifications)         │
└─────────────────────────────────────────────────────────┘
```

### Critical Dependencies

1. **ECR must exist before**:
   - Deploy.sh can build/push images
   - ECS task definition references ECR repository URL

2. **IAM roles must exist before**:
   - ECS service can use them
   - CodeDeploy can assume them

3. **ALB listeners must depend on BOTH target groups**:
   - Prevents premature TG deletion
   - CodeDeploy needs both TGs to exist

4. **ECS service references**:
   - Task definition
   - Target groups
   - Security groups
   - IAM execution role

---

## 3. ECS BLUE-GREEN DEPLOYMENT LIFECYCLE

```
TIME →

T0: Current State
   ┌─────────────────────────────────────────┐
   │  ALB Listener :80  → BLUE TG → Task A   │  ◄── Users here
   │  ALB Listener :9000 → GREEN TG → Task B │
   └─────────────────────────────────────────┘

T1: New Version Built & Pushed
   GitHub Actions:
   • Builds image v2
   • Pushes to ECR
   • Registers NEW task definition v2
   • Triggers CodeDeploy

T2: CodeDeploy Creates Green Tasks (New Version)
   ┌─────────────────────────────────────────┐
   │  ALB :80   → BLUE TG   → Task A (v1)    │  ◄── Still users here
   │  ALB :9000 → GREEN TG  → Task C (v2)    │  ◄── Testing v2 internally
   │                      ↑                   │
   │            NEW TASKS starting...        │
   └─────────────────────────────────────────┘

T3: CodeDeploy Health Checks (Test on :9000)
   • Runs GET /health on :9000 every 15s
   • Needs 2 consecutive successful checks
   • Waits for containers to become healthy
   • If unhealthy after 3 failures → Automatic rollback

T4: Health Checks PASS → Traffic Shift
   CodeDeploy:
   • Flips ALB listener :80 to GREEN TG (v2)
   • Old version (BLUE) moves to :9000 (test)
   
   ┌─────────────────────────────────────────┐
   │  ALB :80   → GREEN TG  → Task C (v2)    │  ◄── Users now here
   │  ALB :9000 → BLUE TG   → Task A (v1)    │  ◄── Old version for rollback
   └─────────────────────────────────────────┘

T5: Deregistration (Drain Old Tasks)
   • 10 second connection draining
   • New connections rejected
   • Existing connections complete
   • Task A (v1) terminated
   
   ┌─────────────────────────────────────────┐
   │  ALB :80   → GREEN TG → Task C (v2)     │  ◄── 2 running
   │             Task D (v2)                  │
   │  ALB :9000 → GREEN TG → Task C (v2)     │  ◄── Same tasks
   │             Task D (v2)                  │
   └─────────────────────────────────────────┘

T6: Desired Count Met
   ECS scales desired count back to 2
   Both listeners now point to same GREEN tasks (v2)

   ┌─────────────────────────────────────────┐
   │  ALB :80   → Task C (v2)                 │
   │  ALB :9000 → Task D (v2)                 │
   │                                          │
   │  BLUE TG: (empty, ready for next deploy) │
   │  GREEN TG: Running (now the "blue")      │
   └─────────────────────────────────────────┘

T7: Deployment Complete
   • Next deploy will use current BLUE TG
   • Cycle repeats


FAILURE SCENARIO (Health Check Fails):

   ┌─────────────────────────────────────────┐
   │  ALB :80   → BLUE TG   → Task A (v1)    │  ◄── STAYS HERE
   │  ALB :9000 → GREEN TG  → Task C (v2)    │  ◄── 3 failed checks
   │                            ✗ ✗ ✗        │
   │  CodeDeploy detects failure              │
   │  AUTOMATIC ROLLBACK TRIGGERED            │
   └─────────────────────────────────────────┘

   • No manual intervention needed
   • Users never see broken version
   • Old version continues serving
```

### Key Mechanics

**Traffic Routing Decision Points:**
1. Health check path: `/health` (must return 200)
2. Check frequency: Every 15 seconds
3. Healthy threshold: 2 consecutive checks
4. Unhealthy threshold: 3 consecutive failures
5. Timeout: 5 seconds

**Rollback Triggers:**
- Any health check fails 3 times
- Task fails to reach healthy state
- CodeDeploy deployment times out

**Zero-Downtime Mechanism:**
- Port 9000 (test) is NEVER the production listener
- Port 80 (prod) traffic ONLY switches AFTER health checks pass
- Old version remains running in parallel (10s drain window)

---

## 4. GitHub Actions Workflow

```
EVENT: Push to main/test/dev
   │
   ▼
┌──────────────────────────────────┐
│ JOB 1: test (runs on all branches)
│ - Checkout code
│ - Setup Python 3.12
│ - Install pip requirements
│ - Run pytest
│ - Build Docker image (CI check)
└──────────────────────────────────┘
   │
   ├─ main/test → Continue to deploy
   │
   └─ dev → STOP (no deploy)

   ▼ (if main or test)
┌──────────────────────────────────┐
│ JOB 2: deploy (depends on test)
│ runs-on: ubuntu-latest
│ permissions:
│   - contents: read
│   - id-token: write (for OIDC)
└──────────────────────────────────┘
   │
   ├─ Step 1: Checkout code
   │
   ├─ Step 2: Determine environment
   │   if main → "production"
   │   if test → "testing"
   │
   ├─ Step 3: AWS Login (OIDC)
   │   role-to-assume: AWS_ROLE_ARN secret
   │   Creates temporary credentials
   │
   ├─ Step 4: Load Configuration
   │   Derives project name from repo
   │   Derives resource names deterministically
   │   Queries AWS for ALB name
   │   Outputs all to steps.terraform.*
   │
   ├─ Step 5: Build & Push Docker Image
   │   docker build
   │   aws ecr get-login-password
   │   docker push (both :TAG and :latest)
   │
   ├─ Step 6: Download Current Task Definition
   │   aws ecs describe-task-definition
   │   Removes immutable fields
   │   Saves to task-definition.json
   │
   ├─ Step 7: Render Task Definition
   │   Update container image
   │   Set environment variables:
   │     - APP_VERSION (git SHA)
   │     - APP_COLOR (blue/green demo)
   │     - ENVIRONMENT (production/testing)
   │
   ├─ Step 8: Blue-Green Deploy
   │   aws-actions/amazon-ecs-deploy-task-definition@v2
   │   Triggers CodeDeploy
   │   wait-for-service-stability: true
   │   (waits for health checks)
   │
   ├─ Step 9: Smoke Test
   │   ./scripts/smoke-test.sh
   │   Tests: GET / (200)
   │   Tests: GET /health (200)
   │   Tests: GET /metrics (200)
   │
   └─ Step 10: Report
       Updates GitHub job summary
       Shows deployment URL
```

### Workflow Branches

| Branch | Test? | Build? | Deploy? | Target |
|--------|-------|--------|---------|--------|
| dev    | ✅    | ✅     | ❌      | Development only |
| test   | ✅    | ✅     | ✅      | :9000 (green test listener) |
| main   | ✅    | ✅     | ✅      | :80 (production listener) |

---

## 5. AWS IAM & OIDC Permissions

```
┌──────────────────────────────────────────────────────────┐
│ GitHub Actions                                            │
│ (OIDC Token)                                              │
└────────────────────┬─────────────────────────────────────┘
                     │
                     │ 1. GitHub generates OIDC token
                     │    sub: repo:owner@ID/repo@ID:*
                     │
                     ▼
        ┌────────────────────────────────┐
        │ AWS STS (sts:AssumeRoleWithWebIdentity)
        │                                 │
        │ Trust Policy Validation:        │
        │ - Issuer: token.actions.github │
        │ - Audience: sts.amazonaws.com  │
        │ - Subject matches pattern      │
        └────────────┬────────────────────┘
                     │
                     │ 2. If valid → Issue temporary
                     │    credentials (1 hour session)
                     │
                     ▼
        ┌────────────────────────────────┐
        │ GitHub Actions Role            │
        │ (bluegreen-test2-github-oidc)  │
        │                                 │
        │ Permissions:                   │
        │ - ECR: Push image              │
        │ - ECS: Describe/Update         │
        │ - CodeDeploy: Create deploy    │
        │ - IAM: PassRole (task role)    │
        │ - CloudWatch: Describe ALB     │
        └────────────────────────────────┘
```

### Role Policies

**GitHub OIDC Role Permissions:**
```
{
  "ecr:*": ["All ECR operations"],
  "ecs:DescribeClusters": "List ECS clusters",
  "ecs:DescribeServices": "Get service status",
  "ecs:DescribeTaskDefinition": "Get task recipe",
  "ecs:DescribeTasks": "Get task details",
  "ecs:ListTasks": "List running tasks",
  "ecs:UpdateService": "Update task definition",
  "codedeploy:CreateDeployment": "Start deployment",
  "codedeploy:GetDeployment": "Check deployment status",
  "codedeploy:GetDeploymentConfig": "Get config",
  "codedeploy:ListDeployments": "List past deployments",
  "iam:PassRole": "Let ECS use execution role",
  "elbv2:DescribeLoadBalancers": "Find ALB names"
}
```

**ECS Task Execution Role Permissions:**
```
{
  "ecr:GetAuthorizationToken": "Login to ECR",
  "ecr:BatchGetImage": "Pull image layers",
  "ecr:GetDownloadUrlForLayer": "Get download URLs",
  "logs:CreateLogStream": "Create log stream",
  "logs:PutLogEvents": "Write logs to CloudWatch"
}
```

**CodeDeploy Role Permissions:**
```
{
  "ecs:*": "Full ECS access",
  "elasticloadbalancing:*": "Full ALB control",
  "cloudwatch:*": "Full metrics access"
}
```

### OIDC Trust Policy (The Fix Applied)

```hcl
Condition = {
  StringLike = {
    "token.actions.githubusercontent.com:sub" = [
      # Classic format (old organizations)
      "repo:mrityunjay-genai/bluegreen_test2:*",
      
      # Immutable format (new organizations)
      "repo:mrityunjay-genai@*/bluegreen_test2@*:*"
    ]
  }
  StringEquals = {
    "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
  }
}
```

---

## 6. Failure Points & Mitigation

### Critical Failure Points

| # | Component | Failure Scenario | Impact | Mitigation |
|---|-----------|------------------|--------|-----------|
| 1 | OIDC Trust Policy | Subject claim mismatch | GitHub auth fails, deploy blocked | Support both immutable + classic formats |
| 2 | Terraform Installation | Missing in GitHub Actions | `terraform` command not found | Use hashicorp/setup-terraform action |
| 3 | Terraform Backend | No S3 backend for state | Cannot read Terraform outputs | Derive resource names deterministically |
| 4 | ECR Token Expiration | Credentials expire during build | 403 Forbidden on docker push | Get credentials immediately before push |
| 5 | Health Check Path | `/health` endpoint broken | Automatic rollback triggered | Test health check locally before commit |
| 6 | Task Definition | Image URI incorrect | ECS cannot pull image | Validate image exists in ECR first |
| 7 | Security Groups | ECS task SG blocks ALB | Health checks fail, rollback | Ensure ECS SG allows ALB SG on port 8000 |
| 8 | ALB Target Group | Health check threshold too low | False rollbacks | 2 healthy checks required, 3 failures |
| 9 | CodeDeploy Timing | Long build → Task not ready | Deployment times out | Increase wait-for-service-stability timeout |
| 10 | DNS Resolution | ALB DNS name not found | Smoke test fails | Query AWS for current ALB DNS |

### Failure Hierarchy

```
Severity 1 (Complete Failure):
├─ OIDC authentication fails
├─ GitHub Actions can't get AWS credentials
├─ Terraform state unavailable
└─ No way to get resource names

Severity 2 (Partial Failure):
├─ Docker image build fails
├─ ECR push fails
├─ Task definition registration fails
└─ Pipeline stops, old version still live

Severity 3 (Automatic Rollback):
├─ Health check fails (GET /health)
├─ Task becomes unhealthy
├─ CodeDeploy detects failure
└─ Traffic stays on old version ✓ (Safe)

Severity 4 (Post-Deployment):
├─ Application bug in new version
├─ Manual investigation needed
├─ Can trigger new deploy to fix
└─ Or manually rollback via deploy.sh
```

---

## Summary Table

| Aspect | Details |
|--------|---------|
| **Deployment Model** | Blue-Green with automatic health check rollback |
| **Zero Downtime** | Yes - via parallel task execution & traffic shift after health check |
| **Rollback Trigger** | 3 consecutive failed health checks on :9000 |
| **Blast Radius if Broken** | 10 seconds max (deregistration delay) |
| **Authentication** | GitHub OIDC (no stored AWS keys) |
| **Infrastructure as Code** | Terraform (36 resources) |
| **CI/CD** | GitHub Actions (2 jobs: test + deploy) |
| **Regions** | us-east-2 (Ohio) |
| **Cost Drivers** | ALB ($16/mo) + 2 Fargate tasks ($0.05/hr) |
| **Testing** | Pytest (11 tests) + Docker build + Smoke tests |
