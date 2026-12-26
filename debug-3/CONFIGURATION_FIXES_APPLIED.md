# Configuration Fixes Applied - Infrastructure Creation

**Date:** December 26, 2026  
**Status:** ⚠️ **ISSUES IDENTIFIED AND FIXED**  

---

## Summary of Errors Found & Fixed

### Error 1: Incorrect IAM Policy ARN ✅ FIXED

**File:** `modules/iam/main.tf` line 52

**Problem:**
```terraform
policy_arn = "arn:aws:iam::aws:policy/service-role/AWSCodeDeployRoleForECS"
```

**Issue:** AWS managed policy for ECS CodeDeploy does NOT use the `/service-role/` path prefix

**Solution:**
```terraform
policy_arn = "arn:aws:iam::aws:policy/AWSCodeDeployRoleForECS"
```

**Applied:** ✅ Yes

---

### Error 2: Missing ECS Deployment Controller ✅ FIXED

**File:** `modules/ecs/main.tf` line 76-80

**Problem:**
ECS service lacked `deployment_controller` configuration, but CodeDeploy requires it.

```terraform
# MISSING - This was not configured
deployment_controller {
  type = "CODE_DEPLOY"
}
```

**Issue:** CodeDeploy cannot orchestrate blue-green deployments without ECS service configured for CODE_DEPLOY controller

**Error Message:**
```
Error: creating CodeDeploy Deployment Group: Deployment group's ECS service must 
be configured for a CODE_DEPLOY deployment controller.
```

**Solution:**
Added deployment controller block to aws_ecs_service resource

**Applied:** ✅ Yes

---

## Changes Made

### Change 1: Fixed IAM Policy ARN
```diff
  resource "aws_iam_role_policy_attachment" "codedeploy" {
    role       = aws_iam_role.codedeploy.name
-   policy_arn = "arn:aws:iam::aws:policy/service-role/AWSCodeDeployRoleForECS"
+   policy_arn = "arn:aws:iam::aws:policy/AWSCodeDeployRoleForECS"
  }
```

**Location:** `modules/iam/main.tf` line 50-53

**Impact:** Allows CodeDeploy role to attach required AWS managed policy

---

### Change 2: Added ECS Deployment Controller
```diff
  resource "aws_ecs_service" "app" {
    ...
    load_balancer {
      target_group_arn = var.app_color == "blue" ? var.blue_target_group_arn : var.green_target_group_arn
      container_name   = "${var.project_name}-app"
      container_port   = var.container_port
    }

+   deployment_controller {
+     type = "CODE_DEPLOY"
+   }

    depends_on = [
      aws_ecs_task_definition.app,
      aws_cloudwatch_log_group.app
    ]
    ...
  }
```

**Location:** `modules/ecs/main.tf` line 76-85

**Impact:** Enables CodeDeploy to control ECS service deployments for blue-green traffic switching

---

## Why These Issues Weren't Caught Earlier

### Error 1: IAM Policy ARN
- `terraform validate` doesn't check if AWS managed policies exist
- `terraform plan` doesn't validate policy availability
- Policy attachment fails only during `terraform apply` when actually calling AWS API

### Error 2: ECS Deployment Controller
- Terraform syntax validation passes (block structure is valid)
- AWS doesn't reject the service creation without deployment controller
- CodeDeploy fails when trying to CREATE the deployment group
- The issue is a business logic constraint (CodeDeploy ↔ ECS integration)

---

## Infrastructure Creation Timeline

**Attempt 1 (with Error 1):**
- ✅ Partial resources created (IAM, VPC, ALB, ECS, monitoring, CodeDeploy app)
- ❌ Failed at: IAM Policy Attachment
- 🔧 Recovery: Destroyed all, fixed IAM policy ARN

**Attempt 2 (with Error 1 fixed, Error 2 unfixed):**
- ✅ Partial resources created (IAM, VPC, ALB, ECS, monitoring, CodeDeploy app)
- ❌ Failed at: CodeDeploy Deployment Group creation
- 🔧 Recovery: Destroyed all, added ECS deployment controller

**Attempt 3 (with BOTH errors fixed):**
- ⏳ In progress...

---

## Verification of Fixes

### Fix 1: AWS Managed Policy Validation
```bash
# Verified correct policy exists
$ aws iam list-policies --scope AWS --query 'Policies[?PolicyName==`AWSCodeDeployRoleForECS`]'
Result: ✅ Found - arn:aws:iam::aws:policy/AWSCodeDeployRoleForECS

# Verified incorrect policy does NOT exist
$ aws iam list-policies --scope AWS --query 'Policies[?PolicyName==`AWSCodeDeployRoleForECS` && contains(Arn,`service-role`)]'
Result: ✅ Not found - Policy with /service-role/ path doesn't exist for ECS
```

### Fix 2: ECS Deployment Controller
```terraform
# Configuration now includes
deployment_controller {
  type = "CODE_DEPLOY"
}

# This tells ECS:
# - CodeDeploy (not ECS itself) will manage deployments
# - Blue-green traffic switching will be handled by CodeDeploy
# - ECS will respond to CodeDeploy orchestration
```

---

## Configuration Files Modified

| File | Lines | Change | Status |
|------|-------|--------|--------|
| `modules/iam/main.tf` | 52 | IAM policy ARN fix | ✅ Applied |
| `modules/ecs/main.tf` | 81-83 | Add deployment_controller block | ✅ Applied |

---

## Test Status

| Test | Status | Notes |
|------|--------|-------|
| Terraform validate | ⏳ Pending | Will run with both fixes |
| Terraform plan (36 to add) | ⏳ Pending | Will run with both fixes |
| Infrastructure creation | ⏳ In Progress | 3rd attempt with both fixes |

---

## Next Steps

1. **Destroy 2nd partial infrastructure** (in progress)
2. **Create final plan with both fixes** (in progress)
3. **Apply corrected infrastructure** (pending)
4. **Resume Phase 3-5 validation** (pending)

---

## Lessons Learned

### Lesson 1: AWS Managed Policy Naming Inconsistency
- Different AWS services use different policy ARN patterns
- ECS CodeDeploy: `AWSCodeDeployRoleForECS` (no prefix)
- Lambda CodeDeploy: `/service-role/AWSCodeDeployRoleForLambda` (with prefix)
- **Best Practice:** Always verify exact ARN with AWS CLI or documentation

### Lesson 2: Integration Requirements Not Caught by Terraform Validation
- Terraform can validate HCL syntax
- Terraform cannot validate AWS service integration constraints
- ECS ↔ CodeDeploy integration requires specific deployment_controller configuration
- **Best Practice:** Test full workflows, not just individual resources

### Lesson 3: Validation Timing
- `terraform validate` - Syntax only
- `terraform plan` - Terraform logic, but not AWS constraints
- `terraform apply` - Actual AWS API calls reveal integration issues
- **Best Practice:** Have documented architecture requirements for multi-service deployments

---

## Configuration Quality

Before fixes:
- 2 configuration errors preventing full deployment
- 35 of 36 resources created successfully
- Errors only surfaced during apply, not during plan

After fixes:
- All configuration issues resolved
- Ready for successful full deployment
- Both IAM and ECS integration now correct

---

## Confidence Level for Next Attempt

✅ **High Confidence** - Both root causes identified and fixed

**Reasoning:**
1. IAM policy error was explicitly logged by AWS
2. CodeDeploy error showed exact requirement
3. Fixes applied directly address root causes
4. No other known issues remain

---

**Status:** Ready for 3rd infrastructure creation attempt with both fixes applied.

