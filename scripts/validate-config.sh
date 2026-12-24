#!/usr/bin/env bash
################################################################################
# Validate Configuration - Check that terraform.tfvars matches git and workflow
################################################################################

set -euo pipefail

# Get repo root - handles both direct script execution and sourcing
if [[ -n "${BASH_SOURCE[0]:-}" ]]; then
    REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
else
    REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
fi
TF_DIR="$REPO_ROOT/terraform"
WORKFLOW_FILE="$REPO_ROOT/.github/workflows/deploy.yml"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Counters
PASSED=0
FAILED=0
WARNINGS=0

pass() {
    echo -e "${GREEN}✓${NC} $1"
    ((PASSED+=1))
}

fail() {
    echo -e "${RED}✗${NC} $1"
    ((FAILED+=1))
}

warn() {
    echo -e "${YELLOW}⚠${NC} $1"
    ((WARNINGS+=1))
}

echo ""
echo "Validating Blue-Green Deployment Configuration"
echo "=============================================="
echo ""

# Check 1: terraform.tfvars exists
echo "Check 1: terraform.tfvars exists"
if [[ -f "$TF_DIR/terraform.tfvars" ]]; then
    pass "terraform/terraform.tfvars found"
else
    fail "terraform/terraform.tfvars not found"
    echo "  Run: cp terraform/terraform.tfvars.example terraform/terraform.tfvars"
    exit 1
fi

# Check 2: Extract github_repo from tfvars
echo ""
echo "Check 2: Extracting configuration from terraform.tfvars"
GITHUB_REPO=$(grep "^github_repo = " "$TF_DIR/terraform.tfvars" 2>/dev/null | cut -d'"' -f2 || echo "")
if [[ -z "$GITHUB_REPO" ]]; then
    fail "github_repo not found in terraform.tfvars"
    exit 1
fi
pass "github_repo: $GITHUB_REPO"

# Check 3: Verify github_repo format
echo ""
echo "Check 3: Validating github_repo format"
if [[ $GITHUB_REPO =~ ^[a-zA-Z0-9_-]+/[a-zA-Z0-9_.-]+$ ]]; then
    pass "github_repo format valid (owner/repo)"
else
    fail "github_repo format invalid. Expected format: owner/repo (got: $GITHUB_REPO)"
    exit 1
fi

# Check 4: Extract project_name from tfvars if set, or derive it
echo ""
echo "Check 4: Determining project_name"
PROJECT_NAME_TFVARS=$(grep "^project_name = " "$TF_DIR/terraform.tfvars" 2>/dev/null | cut -d'"' -f2 || echo "")
if [[ -z "$PROJECT_NAME_TFVARS" ]]; then
    # Auto-derive from github_repo
    PROJECT_NAME=$(echo "$GITHUB_REPO" | sed 's|/|-|g')
    pass "project_name auto-derived: $PROJECT_NAME (from github_repo)"
else
    PROJECT_NAME="$PROJECT_NAME_TFVARS"
    pass "project_name explicitly set: $PROJECT_NAME"
fi

# Check 5: Verify git remote matches terraform.tfvars
echo ""
echo "Check 5: Verifying git repository matches terraform.tfvars"
GIT_REMOTE=$(cd "$REPO_ROOT" && git config --get remote.origin.url 2>/dev/null || echo "")
if [[ -z "$GIT_REMOTE" ]]; then
    warn "Could not determine git remote URL"
else
    # Extract owner/repo from SSH or HTTPS URL
    # SSH: git@github.com:owner/repo.git → owner/repo
    # HTTPS: https://github.com/owner/repo.git → owner/repo
    # GIT_REPO=$(echo "$GIT_REMOTE" | sed -E 's|.*[:/]([^/]+)/([^/]+?)(\.git)?$|\1/\2|')
    # GIT_REPO=$(echo "$GIT_REMOTE" | sed -E 's|.*[:/]([^/]+)/([^/]+)(\.git)?$|\1/\2|')
    GIT_REPO=$(echo "$GIT_REMOTE" \
    | sed -E 's#\.git$##' \
    | sed -E 's#.*github[^:/]*[:/]##')
    
    if [[ "$GIT_REPO" == "$GITHUB_REPO" ]]; then
        pass "git remote matches terraform.tfvars: $GIT_REPO"
    else
        warn "git remote ($GIT_REPO) differs from terraform.tfvars ($GITHUB_REPO)"
        warn "  This is OK if you forked the repository with a different name"
        warn "  GitHub Actions will only work if you match your actual repository"
    fi
fi

# Check 6: Terraform outputs
echo ""
echo "Check 6: Checking Terraform outputs"
if cd "$TF_DIR" && terraform validate > /dev/null 2>&1; then
    pass "terraform files are valid"
    
    # Try to get outputs if terraform has been initialized
    if [[ -f "$TF_DIR/.terraform/terraform.tfstate" ]]; then
        ECR_NAME=$(terraform output -raw ecr_repository_name 2>/dev/null || echo "")
        if [[ -n "$ECR_NAME" ]]; then
            pass "ECR repository name: $ECR_NAME"
            if [[ "$ECR_NAME" == "$PROJECT_NAME" ]]; then
                pass "ECR name matches project_name"
            else
                fail "ECR name ($ECR_NAME) doesn't match project_name ($PROJECT_NAME)"
                ((FAILED++))
            fi
        fi
    fi
else
    warn "Terraform validation failed (might need 'terraform init')"
fi

# Check 7: Validate deploy.sh does not source terraform.tfvars
echo ""
echo "Check 7: Validating deploy.sh HCL handling"
DEPLOY_SH="$REPO_ROOT/deploy.sh"
if [[ -f "$DEPLOY_SH" ]]; then
    if grep -q "source.*terraform\.tfvars\|eval.*terraform\.tfvars" "$DEPLOY_SH"; then
        fail "deploy.sh incorrectly sources terraform.tfvars (HCL syntax, not Bash)"
        echo "  terraform.tfvars must be parsed safely using grep/sed, never executed"
        exit 1
    else
        pass "deploy.sh correctly avoids sourcing terraform.tfvars"
    fi
else
    fail "deploy.sh not found: $DEPLOY_SH"
    exit 1
fi

# Check 8: Workflow uses Terraform outputs
echo ""
echo "Check 8: Verifying GitHub Actions workflow uses Terraform outputs"
if [[ -f "$WORKFLOW_FILE" ]]; then
    # Check that workflow loads configuration from Terraform
    if grep -q "Load configuration from Terraform outputs" "$WORKFLOW_FILE"; then
        pass "Workflow dynamically loads configuration from Terraform outputs"
    else
        fail "Workflow does not load Terraform outputs - hardcoded values found"
        exit 1
    fi

    # Verify no hardcoded resource names (except CONTAINER_NAME and APP_COLOR which are constants)
    if grep -q "ECR_REPOSITORY: bluegreen\|ECS_CLUSTER: bluegreen-cluster\|TASK_FAMILY: bluegreen-task\|CODEDEPLOY_APP: bluegreen-app" "$WORKFLOW_FILE"; then
        fail "Workflow still contains hardcoded resource names"
        echo "  Remove hardcoded env vars and use: \${{ steps.terraform.outputs.* }}"
        exit 1
    else
        pass "Workflow correctly avoids hardcoded resource names"
    fi

    # Verify required Terraform outputs are referenced
    for output in ecr_repository ecs_cluster ecs_service task_family codedeploy_app codedeploy_group alb_name; do
        if grep -q "steps.terraform.outputs.$output" "$WORKFLOW_FILE"; then
            pass "  - Terraform output '$output' referenced in workflow"
        else
            fail "  - Missing Terraform output reference: '$output'"
            exit 1
        fi
    done
else
    fail "GitHub Actions workflow not found: $WORKFLOW_FILE"
    ((FAILED++))
    exit 1
fi

# Summary
echo ""
echo "=============================================="
echo "Validation Summary"
echo "=============================================="
echo -e "Passed:  ${GREEN}$PASSED${NC}"
echo -e "Failed:  ${RED}$FAILED${NC}"
echo -e "Warnings: ${YELLOW}$WARNINGS${NC}"
echo ""

if [[ $FAILED -gt 0 ]]; then
    echo -e "${RED}Configuration has errors - fix them before deploying${NC}"
    exit 1
elif [[ $WARNINGS -gt 0 ]]; then
    echo -e "${YELLOW}Configuration has warnings - review them${NC}"
    exit 0
else
    echo -e "${GREEN}All validations passed!${NC}"
    exit 0
fi
