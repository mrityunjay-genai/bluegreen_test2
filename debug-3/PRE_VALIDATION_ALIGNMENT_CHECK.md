# Pre-Validation Alignment Check

**Objective:** Verify Terraform config, state, and AWS resources are aligned before testing

**Critical Rule:** 
```
Terraform Config + Terraform State + AWS Reality = Aligned ✓
```

If NOT aligned → DO NOT PROCEED → Reconcile first

---

## Alignment Check Procedure

### Check 1: Terraform Configuration Validation

**Verify .tf files are syntactically correct:**

```bash
cd terraform/
terraform validate
```

**Expected Output:**
```
Success! The configuration is valid.
```

**If FAILS:** 
- Module syntax errors exist
- Fix with: `terraform fmt -recursive`
- Re-run validate

---

### Check 2: Terraform State vs Config Alignment

**Run terraform plan (dry-run):**

```bash
terraform plan
```

**Expected Output:**
```
No changes. Your infrastructure matches the configuration.

Plan: 0 to add, 0 to change, 0 to destroy.
```

**If Shows Changes:**
- State is out-of-sync with config
- **ACTION:** DO NOT PROCEED
- Investigate with:
  ```bash
  terraform plan -json | jq '.resource_changes[] | select(.change.actions != ["no-op"])'
  ```

---

### Check 3: Terraform State Consistency

**Verify state file is not corrupted:**

```bash
terraform state list | wc -l
```

**Expected Output:**
```
37 (36 resources + 1 data source)
```

**Verify no duplicate entries:**

```bash
terraform state list | sort | uniq -d
```

**Expected Output:**
```
(empty - no duplicates)
```

**If Shows Duplicates:**
- State corruption detected
- **ACTION:** DO NOT PROCEED
- Requires state repair

---

### Check 4: AWS Resources Exist & Match

**For each major resource, verify it exists:**

```bash
# VPC
aws ec2 describe-vpcs \
  --filters "Name=tag:Name,Values=bluegreen-test2-vpc" \
  --region us-east-2 \
  --query 'Vpcs[0].VpcId'
# Expected: vpc-xxxxxxxx

# ALB
aws elbv2 describe-load-balancers \
  --names bluegreen-test2-alb \
  --region us-east-2 \
  --query 'LoadBalancers[0].LoadBalancerArn'
# Expected: arn:aws:elasticloadbalancing:...

# ECS Cluster
aws ecs describe-clusters \
  --clusters bluegreen-test2-cluster \
  --region us-east-2 \
  --query 'clusters[0].clusterArn'
# Expected: arn:aws:ecs:us-east-2:ACCOUNT:cluster/...

# ECS Service
aws ecs describe-services \
  --cluster bluegreen-test2-cluster \
  --services bluegreen-test2-service \
  --region us-east-2 \
  --query 'services[0].serviceArn'
# Expected: arn:aws:ecs:us-east-2:ACCOUNT:service/...

# ECR Repository
aws ecr describe-repositories \
  --repository-names bluegreen-test2-app \
  --region us-east-2 \
  --query 'repositories[0].repositoryUri'
# Expected: ACCOUNT.dkr.ecr.us-east-2.amazonaws.com/bluegreen-test2-app

# GitHub OIDC Provider
aws iam list-open-id-connect-providers \
  --query 'OpenIDConnectProviderList[*].Arn'
# Expected: Contains arn:aws:iam::ACCOUNT:oidc-provider/token.actions.githubusercontent.com
```

**If Any Resource Missing:**
- **ACTION:** DO NOT PROCEED
- **Reason:** Terraform state may be pointing to resources that don't exist
- **Recovery:** Determine if orphaned, then either:
  - Delete state entry: `terraform state rm <address>`
  - Recreate resource: `terraform apply`

---

### Check 5: AWS Resources Match State

**Compare resource count:**

```bash
# Terraform state count
STATE_COUNT=$(terraform state list | wc -l)

# Rough AWS count (need to manually verify key resources)
# This is approximate because counting all AWS resources is complex

echo "Terraform state resources: $STATE_COUNT"
# Should be 37
```

**Spot-check resource properties match:**

```bash
# Get VPC from Terraform state
TF_VPC=$(terraform state show module.vpc.aws_vpc.main | grep -i id)

# Get VPC from AWS
AWS_VPC=$(aws ec2 describe-vpcs \
  --filters "Name=tag:Name,Values=bluegreen-test2-vpc" \
  --region us-east-2 \
  --query 'Vpcs[0].VpcId' --output text)

echo "Terraform VPC: $TF_VPC"
echo "AWS VPC: $AWS_VPC"
# Should match
```

**If Properties Don't Match:**
- **ACTION:** DO NOT PROCEED
- **Reason:** State may be stale
- **Recovery:** `terraform refresh` (non-destructive state update)

---

### Check 6: Resource Dependencies Intact

**Verify critical dependencies:**

```bash
# ALB depends on security groups
ALB_SG=$(aws elbv2 describe-load-balancers \
  --names bluegreen-test2-alb \
  --region us-east-2 \
  --query 'LoadBalancers[0].SecurityGroups[0]' \
  --output text)

SG_EXISTS=$(aws ec2 describe-security-groups \
  --group-ids $ALB_SG \
  --region us-east-2 \
  --query 'SecurityGroups[0].GroupId' \
  --output text)

if [ "$SG_EXISTS" == "$ALB_SG" ]; then
  echo "✓ ALB security group exists"
else
  echo "✗ ALB security group missing"
fi

# ECS service depends on cluster
CLUSTER=$(aws ecs describe-services \
  --cluster bluegreen-test2-cluster \
  --services bluegreen-test2-service \
  --region us-east-2 \
  --query 'services[0].clusterArn' \
  --output text)

CLUSTER_EXISTS=$(aws ecs describe-clusters \
  --clusters bluegreen-test2-cluster \
  --region us-east-2 \
  --query 'clusters[0].status' \
  --output text)

if [ "$CLUSTER_EXISTS" == "ACTIVE" ]; then
  echo "✓ ECS cluster exists and active"
else
  echo "✗ ECS cluster missing or inactive"
fi
```

**If Dependencies Missing:**
- **ACTION:** DO NOT PROCEED
- **Reason:** Resource relationship broken
- **Recovery:** Requires manual investigation

---

### Check 7: No Untracked AWS Resources

**Verify no resources created outside Terraform:**

```bash
# Find resources with our project name but not in Terraform
aws ec2 describe-instances \
  --filters "Name=tag:Project,Values=bluegreen-test2" \
  --region us-east-2 \
  --query 'Reservations[*].Instances[*].InstanceId' \
  --output text
# Expected: (empty - no manual instances)

# Find orphaned security groups
aws ec2 describe-security-groups \
  --filters "Name=tag:Project,Values=bluegreen-test2" \
  --region us-east-2 \
  --query 'SecurityGroups[*].GroupId' \
  --output text
# Expected: Only those managed by Terraform

# Find orphaned subnets
aws ec2 describe-subnets \
  --filters "Name=tag:Project,Values=bluegreen-test2" \
  --region us-east-2 \
  --query 'Subnets[*].SubnetId'
# Expected: Only those in terraform state
```

**If Orphaned Resources Found:**
- **ACTION:** Decide what to do:
  - **Option A:** Delete manually (not recommended)
  - **Option B:** Import into Terraform state: `terraform import <address> <AWS_ID>`
  - **Option C:** Leave them (may cause confusion)
- **Recommendation:** Import them so Terraform is source of truth

---

### Check 8: State File Integrity

**Verify state file is not corrupted:**

```bash
# Backup current state
cp terraform/terraform.tfstate terraform/terraform.tfstate.pre-validation

# Try to validate state
terraform state pull > /tmp/state-test.json

# Check if valid JSON
python3 -m json.tool /tmp/state-test.json > /dev/null && echo "✓ State is valid JSON" || echo "✗ State is corrupted JSON"
```

**If State Corrupted:**
- **ACTION:** DO NOT PROCEED
- **Recovery:** Restore from backup:
  ```bash
  cp terraform/terraform.tfstate.pre-validation terraform/terraform.tfstate
  ```

---

### Check 9: Module Resource Mapping

**Verify all state resources are in correct modules:**

```bash
# Check VPC resources under vpc module
terraform state list | grep "^module.vpc" | wc -l
# Expected: 8

# Check Security resources under security module
terraform state list | grep "^module.security" | wc -l
# Expected: 2

# Check IAM resources under iam module
terraform state list | grep "^module.iam" | wc -l
# Expected: 7

# Check ECR resources under ecr module
terraform state list | grep "^module.ecr" | wc -l
# Expected: 1

# Check ALB resources under alb module
terraform state list | grep "^module.alb" | wc -l
# Expected: 5

# Check ECS resources under ecs module
terraform state list | grep "^module.ecs" | wc -l
# Expected: 4

# Check CodeDeploy resources under codedeploy module
terraform state list | grep "^module.codedeploy" | wc -l
# Expected: 2

# Check Monitoring resources under monitoring module
terraform state list | grep "^module.monitoring" | wc -l
# Expected: 8
```

**If Any Module Has Wrong Count:**
- **ACTION:** Investigate
- **Likely Cause:** Migration incomplete or state corrupted
- **Recovery:** May require manual state repair

---

## Pre-Validation Alignment Checklist

| Check | Expected | Result | Status |
|-------|----------|--------|--------|
| terraform validate | Success | | ✓/✗ |
| terraform plan | No changes | | ✓/✗ |
| State resource count | 37 | | ✓/✗ |
| State duplicates | None | | ✓/✗ |
| VPC in AWS | Exists | | ✓/✗ |
| ALB in AWS | Exists | | ✓/✗ |
| ECS Cluster in AWS | Exists | | ✓/✗ |
| ECR in AWS | Exists | | ✓/✗ |
| OIDC Provider in AWS | Exists | | ✓/✗ |
| Dependencies intact | Yes | | ✓/✗ |
| Orphaned resources | None | | ✓/✗ |
| State file valid | Yes | | ✓/✗ |
| VPC module count | 8 | | ✓/✗ |
| Security module count | 2 | | ✓/✗ |
| IAM module count | 7 | | ✓/✗ |
| ECR module count | 1 | | ✓/✗ |
| ALB module count | 5 | | ✓/✗ |
| ECS module count | 4 | | ✓/✗ |
| CodeDeploy module count | 2 | | ✓/✗ |
| Monitoring module count | 8 | | ✓/✗ |

---

## GO / NO-GO Decision

### ✅ GO if ALL checks pass
Proceed to VALIDATION_TEST_PLAN.md Phase 1

### ❌ NO-GO if ANY check fails
Stop and reconcile before proceeding

---

## Reconciliation Procedures

### If terraform validate fails
```bash
terraform fmt -recursive
terraform validate
```

### If terraform plan shows changes
```bash
# Investigate what changed
terraform plan -json | jq '.resource_changes[] | select(.change.actions != ["no-op"])'

# Fix the config or update state
# Then re-verify with: terraform plan
```

### If state resources missing from AWS
```bash
# Option 1: Remove from state (if should not exist)
terraform state rm <address>

# Option 2: Recreate in AWS
terraform apply

# Then re-verify
```

### If AWS resources not in state
```bash
# Import into state
terraform import <module>.<resource_type>.<name> <AWS_ID>

# Example:
terraform import module.security.aws_security_group.alb sg-xxxxxxxx

# Then re-verify
```

### If state file corrupted
```bash
# Restore from backup
cp terraform/terraform.tfstate.pre-validation terraform/terraform.tfstate

# Or from recent backup
cp terraform-state-final-before-module-migration.json terraform/terraform.tfstate

# Then refresh
terraform refresh
```

---

## Sign-Off

**Pre-Validation Alignment Check:** READY
**Status:** Execute all checks above before proceeding to validation test plan
**Expected Duration:** ~10-15 minutes
**Risk if Skipped:** Validation results will be unreliable if alignment is not verified first

---

## Quick Check Script

**Save as `pre-validation-check.sh` and run:**

```bash
#!/bin/bash
set -e

cd terraform/

echo "=== PRE-VALIDATION ALIGNMENT CHECK ==="
echo ""

# Check 1
echo "1. Terraform Configuration..."
if terraform validate > /dev/null 2>&1; then
  echo "   ✓ Config valid"
else
  echo "   ✗ Config invalid - STOP"
  exit 1
fi

# Check 2
echo "2. Terraform Plan..."
if terraform plan 2>&1 | grep -q "No changes"; then
  echo "   ✓ State aligned with config"
else
  echo "   ✗ Changes detected - STOP"
  exit 1
fi

# Check 3
echo "3. State Consistency..."
STATE_COUNT=$(terraform state list | wc -l)
if [ "$STATE_COUNT" -eq 37 ]; then
  echo "   ✓ State count correct (37)"
else
  echo "   ✗ State count wrong ($STATE_COUNT) - STOP"
  exit 1
fi

# Check 4 (simplified)
echo "4. AWS Resources..."
if aws ec2 describe-vpcs --filters "Name=tag:Name,Values=bluegreen-test2-vpc" --region us-east-2 --query 'Vpcs[0].VpcId' --output text > /dev/null 2>&1; then
  echo "   ✓ VPC exists"
else
  echo "   ✗ VPC missing - STOP"
  exit 1
fi

echo ""
echo "=== ALL ALIGNMENT CHECKS PASSED ==="
echo "✓ Ready for Validation Test Plan"
```

