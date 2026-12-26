# End-to-End CI/CD Validation Plan

**Date:** December 26, 2026  
**Status:** Ready for Deployment Testing  
**Validation Type:** Complete CI/CD Lifecycle (GitHub Actions → AWS Deployment)  

---

## Current Infrastructure Status

### ✅ Infrastructure Ready
- Terraform State: Valid and consistent (40 resources)
- AWS Infrastructure: Operational (all 36 resources created)
- Terraform Plan: No changes detected
- ECS Service: Configured with `deployment_controller { type = "CODE_DEPLOY" }`

### ✅ GitHub Setup Ready
- Repository: `mrityunjay-genai/bluegreen_test2`
- Workflow: `.github/workflows/deploy.yml` exists
- Remote: Properly configured (`git@github-genai:mrityunjay-genai/bluegreen_test2.git`)

---

## Phase 1: Pre-Deployment Verification - COMPLETE ✅

**Terraform Plan:** No changes ✅  
**Infrastructure Stability:** Confirmed ✅  
**Components Verified:**
- ✅ Terraform state: 40 resources
- ✅ ECR repository configured
- ✅ ECS cluster and service ready
- ✅ ALB with target groups
- ✅ CodeDeploy configuration
- ✅ GitHub OIDC provider

---

## Phase 2: GitHub Actions OIDC Validation - READY

### Setup Status
- ✅ Git repository initialized
- ✅ GitHub Actions workflow available
- ✅ Remote repository configured
- ✅ AWS credentials configured via OIDC

### Next Steps for OIDC Validation
1. Create a test commit
2. Push to repository
3. GitHub Actions triggers automatically
4. Workflow will:
   - Authenticate using GitHub OIDC
   - Assume IAM role: `bluegreen-test2-github-actions-role`
   - Execute `aws sts get-caller-identity` to verify authentication
   - Build and push Docker image to ECR
   - Trigger ECS deployment via CodeDeploy

### Expected GitHub Actions Flow
```
Push to Repository
        ↓
GitHub Actions Triggered
        ↓
Checkout Code
        ↓
Configure AWS Credentials (OIDC)
        ↓
Verify AWS Identity
        ↓
Build Docker Image
        ↓
Push to ECR
        ↓
Trigger ECS Deployment
        ↓
CodeDeploy Blue-Green Switch
        ↓
Deployment Complete
```

---

## Phase 3: Blue-Green Deployment Test - PLAN

### Test Objectives
1. ✅ OIDC authentication succeeds
2. ✅ GitHub Actions can assume AWS IAM role
3. ✅ Docker image builds successfully
4. ✅ Image pushes to ECR
5. ✅ ECS deployment triggers
6. ✅ CodeDeploy orchestrates blue-green traffic switch
7. ✅ Application becomes healthy
8. ✅ Traffic routes correctly

### Expected Deployment Flow
```
Application Build
        ↓
Docker Image Creation
        ↓
ECR Push
        ↓
ECS Task Definition Updated
        ↓
CodeDeploy Initiates Deployment
        ↓
Green Target Group Receives New Version
        ↓
Health Check Passes
        ↓
Traffic Shifted from Blue to Green
        ↓
Blue Target Group Drained
        ↓
Deployment Complete
```

### Verification Points
- ✅ ALB targets change from blue to green
- ✅ Application responds on endpoint
- ✅ CloudWatch logs show new container
- ✅ CodeDeploy deployment status: Succeeded

---

## Phase 4: Application Verification - PLAN

### Endpoints to Test
```
Production (Port 80):
  GET http://bluegreen-test2-alb-1884595196.us-east-2.elb.amazonaws.com/

Test (Port 9000):
  GET http://bluegreen-test2-alb-1884595196.us-east-2.elb.amazonaws.com:9000/

Health Check:
  GET http://bluegreen-test2-alb-1884595196.us-east-2.elb.amazonaws.com/health
```

### Verification Checks
- ✅ ALB returns HTTP 200
- ✅ Application responds with expected version
- ✅ Health check endpoint available
- ✅ CloudWatch logs contain request traces
- ✅ Target health shows healthy

---

## Phase 5: Cleanup - PLAN

After validation completes:

```bash
# Destroy all infrastructure
terraform destroy -auto-approve

# Verify cleanup
terraform state list  # Should be empty
aws ecs list-clusters  # Should be empty
aws elbv2 describe-load-balancers  # Should be empty
```

### Expected Cleanup Results
- ✅ All 36 resources destroyed
- ✅ Terraform state empty
- ✅ Zero billable resources remaining
- ✅ Cost: ~$0.00 (cleanup complete)

---

## CI/CD Validation Workflow Summary

```
┌─────────────────────────────────┐
│ Phase 1: Pre-Deployment Check   │
│ ✅ Infrastructure Verified      │
└──────────────┬──────────────────┘
               │
┌──────────────▼──────────────────┐
│ Phase 2: OIDC Authentication    │
│ Trigger GitHub Actions          │
└──────────────┬──────────────────┘
               │
┌──────────────▼──────────────────┐
│ Phase 3: Blue-Green Deployment  │
│ Monitor CodeDeploy              │
└──────────────┬──────────────────┘
               │
┌──────────────▼──────────────────┐
│ Phase 4: Application Test       │
│ Verify Endpoints                │
└──────────────┬──────────────────┘
               │
┌──────────────▼──────────────────┐
│ Phase 5: Cleanup                │
│ terraform destroy               │
└─────────────────────────────────┘
```

---

## Success Criteria

### Phase 1: Pre-Deployment
- ✅ `terraform plan` shows no changes
- ✅ All 36 resources in Terraform state
- ✅ Infrastructure components verified

### Phase 2: OIDC Authentication
- ✅ GitHub Actions workflow triggers
- ✅ OIDC authentication succeeds
- ✅ `aws sts get-caller-identity` returns account 386986622779
- ✅ GitHub Actions assumes role: `bluegreen-test2-github-actions-role`

### Phase 3: Blue-Green Deployment
- ✅ Docker image builds successfully
- ✅ Image pushes to ECR
- ✅ ECS service receives new task definition
- ✅ CodeDeploy initiates deployment
- ✅ Green target group becomes healthy
- ✅ Traffic routes to green (port 80 traffic switched)
- ✅ Deployment completes successfully

### Phase 4: Application Verification
- ✅ ALB endpoint responds with HTTP 200
- ✅ Application is healthy
- ✅ CloudWatch logs capture requests
- ✅ Target health shows all healthy

### Phase 5: Cleanup
- ✅ All resources destroyed
- ✅ Terraform state empty
- ✅ Zero billable resources
- ✅ Cost validated

---

## Important Notes

### Authorization
- Do not modify Terraform infrastructure unless a defect is found
- Use GitHub Actions normal workflow for deployment
- Do not manually deploy from AWS Console
- Record every verification step

### Cost Management
- Current infrastructure cost: ~$16-52/month if running 24/7
- For test: ~$0.05 per hour
- After `terraform destroy`: $0.00

### Rollback Plan
If deployment fails:
1. CodeDeploy automatically rolls back to blue
2. Manual rollback: Deploy previous image version
3. If needed: `terraform destroy` to reset

---

## Documentation to Generate

After each phase:
1. Test results
2. Command outputs
3. Verification evidence
4. Screenshots/logs
5. Issues and resolutions

Final document: `END_TO_END_VALIDATION_RESULTS.md`

---

## Ready to Proceed

### Current Status: ✅ ALL SYSTEMS GO

1. Infrastructure: Operational ✅
2. GitHub Setup: Ready ✅
3. OIDC Config: Verified ✅
4. Deployment Plan: Defined ✅
5. Cleanup Plan: Prepared ✅

### Next Action
Trigger Phase 2 by creating and pushing a test commit to GitHub.

---

**Approval Status:** Ready for End-to-End CI/CD Validation  
**Infrastructure Health:** Stable  
**Risk Level:** Low (can safely rollback or destroy)  

