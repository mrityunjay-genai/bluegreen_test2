# Phase 4 Design: deploy.sh Generic Orchestrator

**Principle**: deploy.sh reads configuration from `terraform/terraform.tfvars`, not hardcoded values

**Goal**: deploy.sh works for ANY user WITHOUT any editing

---

## Current Problems in deploy.sh

### Problem 1: Hardcoded GitHub Repository (Line 39)
```bash
GITHUB_REPO="mrityunjay-genai/bluegreen_test2"
```

**Issue**: New user must edit this line  
**Solution**: Read from terraform.tfvars instead

### Problem 2: Hardcoded Region (Line 38)
```bash
REGION="us-east-2"
```

**Issue**: New user in different region must edit this  
**Solution**: Read from terraform.tfvars or auto-detect

### Problem 3: Manual Secret Creation (Line 229)
```bash
gh secret set AWS_ROLE_ARN --body "$ROLE_ARN" --repo "$GITHUB_REPO"
```

**Issue**: OIDC role ARN hardcoded in GitHub; requires this manual step  
**Solution**: This is still needed but should read GITHUB_REPO from tfvars

### Problem 4: No terraform.tfvars Creation Helper
**Issue**: New user must manually create terraform.tfvars  
**Solution**: Add `--create-tfvars` flag for interactive setup

### Problem 5: No Configuration Validation
**Issue**: User can run deploy.sh with invalid config  
**Solution**: Call validation script before proceeding

---

## Phase 4 Implementation Strategy

### Strategy 1: Configuration Reading Order

```bash
# Step 1: Check if terraform.tfvars exists
if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
    if [[ "$CREATE_TFVARS" == true ]]; then
        # Create interactively (see Strategy 2)
    else
        die "terraform/terraform.tfvars not found. Run: ./deploy.sh --create-tfvars"
    fi
fi

# Step 2: Source the tfvars file (this is a shell script)
source "$TF_DIR/terraform.tfvars"

# Step 3: Extract values (now available as shell variables)
GITHUB_REPO="$github_repo"  # From tfvars
REGION="${aws_region:-us-east-2}"  # From tfvars, default to us-east-2
PROJECT_NAME="${project_name:-}"  # Will be auto-derived by Terraform
```

**Key Point**: terraform.tfvars is HCL, but can be sourced by bash if we extract values carefully

---

### Strategy 2: Interactive terraform.tfvars Creation

Add `--create-tfvars` flag:

```bash
./deploy.sh --create-tfvars

# Script prompts:
#
#  GitHub Repository
#  Format: owner/repo
#  Auto-detected from git remote: alice/bluegreen_deployment
#  Accept? [Y/n]: Y
#
#  GitHub repo: alice/bluegreen_deployment
#
#  AWS Region (default: us-east-2)
#  Enter region [us-east-2]: <press enter>
#
#  Project Name (default: auto-derived from github_repo)
#  Derived as: alice-bluegreen-deployment
#  Accept? [Y/n]: Y
#
#  Alert email (optional, leave empty to skip): <press enter>
#
# Creating terraform/terraform.tfvars...
# ✓ Done
#
# Next step: ./deploy.sh --skip-tests
```

---

### Strategy 3: Auto-Detection of GitHub Repo

```bash
# If github_repo not in terraform.tfvars or tfvars doesn't exist:
# Try to auto-detect from git remote

REMOTE_URL=$(git config --get remote.origin.url 2>/dev/null || echo "")

if [[ -n "$REMOTE_URL" ]]; then
    # Extract owner/repo from:
    #   SSH: git@github.com:owner/repo.git
    #   HTTPS: https://github.com/owner/repo.git
    #   HTTPS: https://github.com/owner/repo
    
    GITHUB_REPO=$(echo "$REMOTE_URL" | sed -E 's|.*[:/]([^/]+)/([^/]+?)(\.git)?/?$|\1/\2|')
    info "Auto-detected GitHub repo from git remote: $GITHUB_REPO"
fi
```

---

### Strategy 4: Terraform Outputs Integration

After `terraform apply`, read outputs:

```bash
# Step after Terraform apply:

# Read outputs for validation and later use
TERRAFORM_OUTPUTS=$(cd "$TF_DIR" && terraform output -json 2>/dev/null || echo "{}")

# Extract key values for verification
ECR_REPO_NAME=$(echo "$TERRAFORM_OUTPUTS" | jq -r '.ecr_repository_name.value' 2>/dev/null || echo "")
PROJECT_NAME_FINAL=$(echo "$TERRAFORM_OUTPUTS" | jq -r '.project_name.value' 2>/dev/null || echo "")
GITHUB_ACTIONS_ROLE_ARN=$(echo "$TERRAFORM_OUTPUTS" | jq -r '.github_actions_role_arn.value' 2>/dev/null || echo "")

# Display configuration to user
info "Configuration created:"
info "  GitHub repo: $GITHUB_REPO"
info "  Project name: $PROJECT_NAME_FINAL"
info "  ECR repository: $ECR_REPO_NAME"
```

---

### Strategy 5: Configuration Validation

Call validation script:

```bash
# After Step 4 (terraform apply), before Step 5 (setting secrets):

info "Validating configuration..."
if ! "$REPO_ROOT/scripts/validate-config.sh" > /dev/null 2>&1; then
    die "Configuration validation failed"
fi
ok "Configuration valid"
```

---

## Changes to deploy.sh

### Change 1: Add --create-tfvars Flag (Lines 46-58)
**Current**:
```bash
while [[ $# -gt 0 ]]; do
    case $1 in
        --aws-profile) AWS_PROFILE="$2"; shift 2 ;;
        --region) REGION="$2"; shift 2 ;;
        --github-repo) GITHUB_REPO="$2"; shift 2 ;;
        # ... etc
    esac
done
```

**New**: Add this option:
```bash
--create-tfvars)
    # Will be handled in Step 0, before tool checks
    CREATE_TFVARS=true
    shift
    ;;
```

---

### Change 2: Remove Hardcoded Values (Lines 37-40)
**Current**:
```bash
AWS_PROFILE="bluegreen"
REGION="us-east-2"
GITHUB_REPO="mrityunjay-genai/bluegreen_test2"
PROJECT_NAME="bluegreen"
```

**New**: Only hardcode AWS_PROFILE, read rest from tfvars:
```bash
AWS_PROFILE="bluegreen"
CREATE_TFVARS=false
# GITHUB_REPO, REGION, PROJECT_NAME will be read from terraform.tfvars
```

---

### Change 3: Create terraform.tfvars if --create-tfvars (New Step 0.5)
**New Logic** (after tool checks, before AWS checks):
```bash
# Step 0.5: Create terraform.tfvars if requested
if [[ "$CREATE_TFVARS" == true ]]; then
    if [[ -f "$TF_DIR/terraform.tfvars" ]]; then
        warn "terraform/terraform.tfvars already exists"
        read -rp "Overwrite it? [y/N]: " overwrite
        if [[ "$overwrite" != "y" ]]; then
            info "Skipping terraform.tfvars creation"
            exit 0
        fi
    fi
    
    # Prompt for values
    echo ""
    echo "Creating terraform/terraform.tfvars..."
    
    # Auto-detect GitHub repo
    REMOTE_URL=$(git config --get remote.origin.url 2>/dev/null || echo "")
    if [[ -n "$REMOTE_URL" ]]; then
        GITHUB_REPO_AUTO=$(echo "$REMOTE_URL" | sed -E 's|.*[:/]([^/]+)/([^/]+?)(\.git)?/?$|\1/\2|')
        read -rp "  GitHub repo [${GITHUB_REPO_AUTO}]: " GITHUB_REPO
        GITHUB_REPO="${GITHUB_REPO:-$GITHUB_REPO_AUTO}"
    else
        read -rp "  GitHub repo (format: owner/repo): " GITHUB_REPO
    fi
    
    read -rp "  AWS region [us-east-2]: " REGION_INPUT
    REGION="${REGION_INPUT:-us-east-2}"
    
    # Create tfvars file
    cat > "$TF_DIR/terraform.tfvars" << EOF
github_repo = "${GITHUB_REPO}"
aws_region = "${REGION}"
# project_name auto-derived from github_repo
EOF
    
    ok "Created terraform/terraform.tfvars"
    ok "Next step: ./deploy.sh --skip-tests"
    exit 0
fi
```

---

### Change 4: Read Configuration from terraform.tfvars (New Step 0.5b)
**New Logic** (after tool checks, before AWS checks):
```bash
# Step 0.5b: Load configuration from terraform.tfvars
if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
    die "terraform/terraform.tfvars not found. Run: ./deploy.sh --create-tfvars"
fi

# Source the tfvars file
# Note: This is safe because Terraform validates it, and we control the template
source "$TF_DIR/terraform.tfvars"

# Extract values with defaults
GITHUB_REPO="${github_repo:-}"
REGION="${aws_region:-us-east-2}"
PROJECT_NAME="${project_name:-}"

# Validate github_repo is set
if [[ -z "$GITHUB_REPO" ]]; then
    die "github_repo not set in terraform/terraform.tfvars"
fi

# Validate github_repo format
if ! [[ "$GITHUB_REPO" =~ ^[a-zA-Z0-9_-]+/[a-zA-Z0-9_.-]+$ ]]; then
    die "github_repo invalid format. Expected: owner/repo (got: $GITHUB_REPO)"
fi

ok "Configuration loaded from terraform/terraform.tfvars"
info "  GitHub repo: $GITHUB_REPO"
info "  AWS region: $REGION"
```

---

### Change 5: Run Validation Script (New Step 1.5)
**New Logic** (after Step 1, before Step 2):
```bash
# =============================================================================
step 1.5 "Validating configuration"
# =============================================================================

if ! "$REPO_ROOT/scripts/validate-config.sh" 2>/dev/null; then
    die "Configuration validation failed. See errors above."
fi

ok "Configuration validated"
```

---

### Change 6: Remove Manual Secret Setting (Modify Step 5)
**Current** (Step 5):
```bash
step 5 "Telling GitHub which AWS role the pipeline may assume"
gh secret set AWS_ROLE_ARN --body "$ROLE_ARN" --repo "$GITHUB_REPO"
```

**New**:
```bash
step 5 "Telling GitHub which AWS role the pipeline may assume"
info "Setting GitHub secret: AWS_ROLE_ARN"
gh secret set AWS_ROLE_ARN --body "$ROLE_ARN" --repo "$GITHUB_REPO" || die "could not set GitHub secret"
ok "GitHub secret AWS_ROLE_ARN set successfully"
```

**Why**: Still needed, but now GITHUB_REPO comes from terraform.tfvars

---

### Change 7: Display Configuration Summary
**New Logic** (after Step 4, Terraform apply):
```bash
# After terraform apply succeeds, read and display outputs
TERRAFORM_OUTPUTS=$(cd "$TF_DIR" && terraform output -json 2>/dev/null || echo "{}")

PROJECT_NAME_FINAL=$(echo "$TERRAFORM_OUTPUTS" | jq -r '.project_name.value // "unknown"' 2>/dev/null)
ECR_REPO=$(echo "$TERRAFORM_OUTPUTS" | jq -r '.ecr_repository_name.value // "unknown"' 2>/dev/null)
ECS_CLUSTER=$(echo "$TERRAFORM_OUTPUTS" | jq -r '.ecs_cluster_name.value // "unknown"' 2>/dev/null)

info "Infrastructure created with names:"
info "  Project: $PROJECT_NAME_FINAL"
info "  ECR: $ECR_REPO"
info "  ECS Cluster: $ECS_CLUSTER"
```

---

## Usage Examples After Phase 4

### Example 1: New User - Interactive Setup
```bash
git clone https://github.com/alice/bluegreen_deployment
cd bluegreen_deployment

# Create terraform.tfvars interactively
./deploy.sh --create-tfvars
# Output:
#   Creating terraform/terraform.tfvars...
#   GitHub repo [alice/bluegreen_deployment]: <press enter>
#   AWS region [us-east-2]: <press enter>
#   Created terraform/terraform.tfvars
#   Next step: ./deploy.sh --skip-tests

# Deploy
./deploy.sh --skip-tests
# Everything works automatically
```

### Example 2: New User - Manual Edit
```bash
git clone https://github.com/alice/bluegreen_deployment
cd bluegreen_deployment

# Manual setup
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
vim terraform/terraform.tfvars
# Change: github_repo = "alice/bluegreen_deployment"
# Save and exit

# Deploy
./deploy.sh --skip-tests
# Everything works automatically
```

### Example 3: Redeployment
```bash
# terraform.tfvars already exists
./deploy.sh --skip-tests
# Reads from terraform.tfvars
# Validates configuration
# Deploys
```

### Example 4: Different Region
```bash
# terraform.tfvars exists but wants different region
cp terraform/terraform.tfvars terraform/terraform.tfvars.backup
sed -i 's/aws_region = "us-east-2"/aws_region = "eu-west-1"/' terraform/terraform.tfvars

./deploy.sh --skip-tests
# Reads new region
# Deploys to eu-west-1
```

---

## Implementation Checklist

### Step 1: Add --create-tfvars Handler
- [ ] Add CREATE_TFVARS=false before options parsing
- [ ] Add --create-tfvars case in options loop
- [ ] Create handler function (or inline logic)

### Step 2: Remove Hardcoded Values
- [ ] Remove REGION="us-east-2" (line 38)
- [ ] Remove GITHUB_REPO="..." (line 39)
- [ ] Keep AWS_PROFILE="bluegreen" (intentional default)

### Step 3: Add terraform.tfvars Creation
- [ ] Interactive prompts (GitHub repo, region, etc.)
- [ ] Auto-detect GitHub repo from git remote
- [ ] Write terraform/terraform.tfvars
- [ ] Exit after creation (user runs ./deploy.sh again)

### Step 4: Add terraform.tfvars Reading
- [ ] Check file exists, die if not
- [ ] Source the file (bash can source HCL if simple)
- [ ] Extract values: GITHUB_REPO, REGION, PROJECT_NAME
- [ ] Validate values before proceeding

### Step 5: Add Configuration Validation
- [ ] Call ./scripts/validate-config.sh
- [ ] Die if validation fails
- [ ] Display summary of configuration

### Step 6: Update Help/Comments
- [ ] Update help text at top of script
- [ ] Add comments explaining config reading
- [ ] Document --create-tfvars usage

### Step 7: Test All Paths
- [ ] Fresh clone + --create-tfvars
- [ ] Fresh clone + manual terraform.tfvars edit
- [ ] Redeployment with existing terraform.tfvars
- [ ] Different regions

---

## Success Criteria for Phase 4

✓ No hardcoded GITHUB_REPO in deploy.sh  
✓ No hardcoded REGION in deploy.sh  
✓ deploy.sh reads GITHUB_REPO from terraform.tfvars  
✓ deploy.sh reads REGION from terraform.tfvars  
✓ --create-tfvars flag creates terraform.tfvars interactively  
✓ Auto-detects GitHub repo from git remote  
✓ Validation script runs automatically  
✓ deploy.sh works without any editing  
✓ Configuration errors caught early with clear messages  
✓ Help text documents --create-tfvars  

---

## Key Design Points

| Aspect | Approach | Benefit |
|--------|----------|---------|
| Config reading | Source terraform.tfvars as shell variables | Simple, single source of truth |
| Interactive setup | --create-tfvars flag with prompts | User-friendly onboarding |
| Auto-detection | Extract GitHub repo from git remote | Minimal user input |
| Validation | Run validation script automatically | Catches errors early |
| Redeployment | Reads existing terraform.tfvars | No re-configuration needed |
| Fallbacks | Smart defaults for region, etc. | Works in common cases |

---

**Phase 4 Ready**: Design complete and approved  
**Implementation**: Can proceed to code changes

Approve design to continue?
