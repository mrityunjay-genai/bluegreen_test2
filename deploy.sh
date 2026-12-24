#!/usr/bin/env bash
################################################################################
#  ONE COMMAND. FROM NOTHING TO A LIVE, MONITORED, BLUE-GREEN DEPLOYMENT.
#
#      ./deploy.sh
#
#  What it does, in order:
#
#      0. checks your tools and your AWS + GitHub logins
#      1. runs the tests locally         (never deploy something you did not test)
#      2. creates the ECR registry       (terraform, targeted)
#      3. builds and pushes the image    (chicken-and-egg: ECS needs an image)
#      4. creates all the AWS infra      (terraform, everything else)
#      5. tells GitHub which role to use (the OIDC role ARN)
#      6. commits and pushes to main     (this is what triggers CI/CD)
#      7. watches the GitHub Actions run (tests -> build -> CodeDeploy)
#      8. watches the blue-green swap    (CodeDeploy shifting traffic)
#      9. smoke-tests the live site
#     10. prints every link you need
#
#  Re-running it is safe. Terraform only changes what drifted.
#
#  Other ways to run it:
#      ./deploy.sh --create-tfvars                 create terraform.tfvars interactively
#      ./deploy.sh --alert-email you@example.com   also email you when an alarm fires
#      ./deploy.sh --preflight-only                just check my machine is ready
#      ./deploy.sh --skip-tests                    skip the local pytest run
#      ./deploy.sh --destroy                       delete everything from AWS
#
# To redeploy anytime:
#       export AWS_PROFILE=bluegreen
#     ./deploy.sh --skip-tests
#     (Configuration is read from terraform/terraform.tfvars)
################################################################################

set -euo pipefail

# Parse arguments
# Note: Configuration comes from terraform/terraform.tfvars, not from command-line defaults
AWS_PROFILE="bluegreen"
ALERT_EMAIL=""
PREFLIGHT_ONLY=false
SKIP_TESTS=false
DESTROY=false
CREATE_TFVARS=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --aws-profile) AWS_PROFILE="$2"; shift 2 ;;
        --alert-email) ALERT_EMAIL="$2"; shift 2 ;;
        --preflight-only) PREFLIGHT_ONLY=true; shift ;;
        --skip-tests) SKIP_TESTS=true; shift ;;
        --destroy) DESTROY=true; shift ;;
        --create-tfvars) CREATE_TFVARS=true; shift ;;
        # Legacy options (kept for backward compatibility, but ignored)
        --region) shift 2 ;;
        --github-repo) shift 2 ;;
        --project-name) shift 2 ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_DIR="$REPO_ROOT/terraform"

export AWS_PROFILE

# ========================================= helpers ===========================
step() {
    local n=$1
    local text=$2
    echo ""
    echo "================================================================================"
    echo "  STEP $n  $text"
    echo "================================================================================"
}

ok() { echo "  [ok]   $1"; }
info() { echo "  ...    $1"; }
warn() { echo "  [warn] $1"; }
die() {
    echo ""
    echo "  [FAILED] $1"
    echo ""
    exit 1
}

have() {
    command -v "$1" &> /dev/null
}

# =============================================================================
# STEP 0a: Handle --create-tfvars flag (interactive setup)
# =============================================================================
if [[ "$CREATE_TFVARS" == true ]]; then
    echo ""
    echo "================================================================================"
    echo "  Creating terraform/terraform.tfvars interactively"
    echo "================================================================================"
    echo ""

    if [[ -f "$TF_DIR/terraform.tfvars" ]]; then
        warn "terraform/terraform.tfvars already exists"
        read -rp "  Overwrite it? [y/N]: " overwrite
        if [[ "$overwrite" != "y" ]]; then
            info "Skipping terraform.tfvars creation"
            exit 0
        fi
    fi

    echo "  Detecting your GitHub repository from git remote..."
    REMOTE_URL=$(git config --get remote.origin.url 2>/dev/null || echo "")

    if [[ -n "$REMOTE_URL" ]]; then
        # Extract owner/repo from SSH or HTTPS URL
        GITHUB_REPO_AUTO=$(echo "$REMOTE_URL" | sed -E 's|.*[:/]([^/]+)/([^/]+?)(\.git)?/?$|\1/\2|')
        read -rp "  GitHub repo [${GITHUB_REPO_AUTO}]: " GITHUB_REPO_INPUT
        GITHUB_REPO="${GITHUB_REPO_INPUT:-$GITHUB_REPO_AUTO}"
    else
        read -rp "  GitHub repo (format: owner/repo): " GITHUB_REPO
        if [[ -z "$GITHUB_REPO" ]]; then
            die "GitHub repo is required"
        fi
    fi

    read -rp "  AWS region [us-east-2]: " REGION_INPUT
    REGION="${REGION_INPUT:-us-east-2}"

    # Create terraform.tfvars
    echo ""
    info "Creating terraform/terraform.tfvars..."
    cat > "$TF_DIR/terraform.tfvars" << EOF
# Configuration for Blue-Green Deployment
# This is the ONLY file you should customize

github_repo = "${GITHUB_REPO}"
aws_region = "${REGION}"

# Demo Configuration - Change this to "green" to flip the demo
app_color = "blue"

# Optional: Override these if needed
# project_name = "myapp"
# desired_count = 2
# alert_email = "you@example.com"
EOF

    ok "Created terraform/terraform.tfvars"
    echo ""
    echo "  Next step: ./deploy.sh --skip-tests"
    echo ""
    exit 0
fi

# =============================================================================
# STEP 0b: Load configuration from terraform/terraform.tfvars
# =============================================================================
if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
    die "terraform/terraform.tfvars not found. Run: ./deploy.sh --create-tfvars"
fi

# Safe HCL parser: extract variable values without executing the file
# Handles both quoted strings and numeric values
# E.g., github_repo = "alice/repo" → alice/repo
# E.g., desired_count = 3 → 3
parse_hcl_var() {
    local var_name="$1"
    local file="$2"
    grep "^${var_name} = " "$file" 2>/dev/null | \
        sed -E 's/^[^=]+= *"?([^"]*)"?.*/\1/' | \
        head -1
}

# Load configuration from terraform.tfvars using safe parsing
GITHUB_REPO=$(parse_hcl_var "github_repo" "$TF_DIR/terraform.tfvars")
REGION=$(parse_hcl_var "aws_region" "$TF_DIR/terraform.tfvars")
PROJECT_NAME=$(parse_hcl_var "project_name" "$TF_DIR/terraform.tfvars")
DESIRED_COUNT=$(parse_hcl_var "desired_count" "$TF_DIR/terraform.tfvars")
APP_COLOR=$(parse_hcl_var "app_color" "$TF_DIR/terraform.tfvars")

# Apply defaults
REGION="${REGION:-us-east-2}"
DESIRED_COUNT="${DESIRED_COUNT:-2}"
APP_COLOR="${APP_COLOR:-blue}"
# project_name defaults are handled by Terraform locals

# Validate github_repo is set and in correct format
if [[ -z "$GITHUB_REPO" ]]; then
    die "github_repo not set in terraform/terraform.tfvars"
fi

if ! [[ "$GITHUB_REPO" =~ ^[a-zA-Z0-9_-]+/[a-zA-Z0-9_.-]+$ ]]; then
    die "github_repo invalid format: $GITHUB_REPO (expected: owner/repo)"
fi

export AWS_REGION="$REGION"

# Display deployment configuration
echo ""
info "========================================"
info "Deployment Configuration"
info "========================================"
info "GitHub Repo:  $GITHUB_REPO"
info "AWS Region:   $REGION"
info "Project Name: ${PROJECT_NAME:-(auto-derived from github_repo)}"
info "Desired Count: $DESIRED_COUNT"
info "App Color:    $APP_COLOR"
info "========================================"
echo ""

# =============================================================================
step 0 "Checking your machine, your AWS login and your GitHub login"
# =============================================================================

for tool in git gh docker aws terraform python; do
    if ! have "$tool"; then
        die "'$tool' is not installed or not on PATH. See README section 2."
    fi
    ok "$tool found"
done

if ! docker info &> /dev/null; then
    die "Docker is installed but not running. Start it and try again."
fi
ok "Docker is running"

# --- AWS: if this profile has no working credentials, ask for them once ------
if ! identity=$(aws sts get-caller-identity --profile "$AWS_PROFILE" --output json 2>/dev/null); then
    warn "AWS profile '$AWS_PROFILE' is not set up (or its keys expired)."
    echo ""
    echo "  Paste the keys from AWS Console -> IAM -> Users -> Security credentials." >&2
    read -rp "  AWS Access Key ID: " key_id
    read -rsp "  AWS Secret Access Key: " secret
    echo ""

    aws configure set aws_access_key_id "$key_id" --profile "$AWS_PROFILE"
    aws configure set aws_secret_access_key "$secret" --profile "$AWS_PROFILE"
    aws configure set region "$REGION" --profile "$AWS_PROFILE"
    aws configure set output json --profile "$AWS_PROFILE"

    if ! identity=$(aws sts get-caller-identity --profile "$AWS_PROFILE" --output json 2>/dev/null); then
        die "Those AWS keys were rejected."
    fi
fi

ACCOUNT=$(echo "$identity" | jq -r '.Account')
WHO=$(echo "$identity" | jq -r '.Arn')
ok "AWS account $ACCOUNT  ($WHO)"
ok "Region $REGION, profile '$AWS_PROFILE'"

# --- GitHub ------------------------------------------------------------------
if ! gh auth status &> /dev/null; then
    die "You are not logged in to GitHub. Run:  gh auth login"
fi
ok "GitHub CLI is logged in"

# PROJECT_NAME may be empty (auto-derived by Terraform), so derive it here for initial image naming
# If not set, derive from github_repo (same logic as Terraform)
PROJECT_NAME_FOR_IMAGE="${PROJECT_NAME:-$(echo "$GITHUB_REPO" | sed 's|/|-|g')}"

REGISTRY="$ACCOUNT.dkr.ecr.$REGION.amazonaws.com"
IMAGE="$REGISTRY/$PROJECT_NAME_FOR_IMAGE"

if [[ "$PREFLIGHT_ONLY" == true ]]; then
    echo ""
    ok "Preflight passed. Your machine is ready. Run ./deploy.sh to deploy."
    exit 0
fi

# =============================================================================
if [[ "$DESTROY" == true ]]; then
    step "X" "DELETING EVERYTHING FROM AWS"
    echo "  This removes the load balancer, ECS, ECR, logs, alarms - everything." >&2
    read -rp "  Type DELETE to confirm: " answer
    if [[ "$answer" != "DELETE" ]]; then
        die "Not confirmed. Nothing was deleted."
    fi

    pushd "$TF_DIR" > /dev/null
    terraform destroy -auto-approve -input=false || die "terraform destroy failed"
    popd > /dev/null
    ok "All AWS resources deleted. You are no longer paying for this."
    exit 0
fi

# =============================================================================
step 1 "Running the tests locally (never deploy what you have not tested)"
# =============================================================================
if [[ "$SKIP_TESTS" == true ]]; then
    warn "Skipped because you passed --skip-tests"
else
    pushd "$REPO_ROOT" > /dev/null
    python3 -m pip install -q -r requirements-dev.txt || die "pip install failed"
    python3 -m pytest -q || die "Tests failed. Fix them before deploying - that is the point of them."
    popd > /dev/null
    ok "All tests passed"
fi

# =============================================================================
step 1.5 "Validating configuration"
# =============================================================================
if ! "$REPO_ROOT/scripts/validate-config.sh" > /dev/null 2>&1; then
    die "Configuration validation failed. See errors above."
fi
ok "Configuration validated"

# =============================================================================
step 2 "Creating the ECR registry (terraform, just this one resource)"
# =============================================================================
# Chicken and egg: ECS cannot start without an image, and the image cannot be
# pushed without a registry. So the registry is created first, on its own.
pushd "$TF_DIR" > /dev/null
terraform init -input=false > /dev/null 2>&1 || die "terraform init failed"
terraform apply -auto-approve -input=false -target=aws_ecr_repository.app > /dev/null 2>&1 || die "Could not create the ECR repository"
popd > /dev/null
ok "ECR registry ready: $IMAGE"

# =============================================================================
step 3 "Building the Docker image and pushing it to ECR"
# =============================================================================
pushd "$REPO_ROOT" > /dev/null
info "logging Docker in to ECR"
pw=$(aws ecr get-login-password --region "$REGION" --profile "$AWS_PROFILE")
echo "$pw" | docker login --username AWS --password-stdin "$REGISTRY" > /dev/null 2>&1 || die "docker login to ECR failed"

# --platform linux/amd64 matters: Fargate is x86. On an ARM laptop the image
# would build fine and then refuse to start in the cloud.
info "building (this takes a minute the first time)"
docker build --platform linux/amd64 -t "${IMAGE}:latest" . || die "docker build failed"
docker push "${IMAGE}:latest" || die "docker push failed"
popd > /dev/null
ok "Image pushed"

# =============================================================================
step 4 "Creating all the AWS infrastructure (terraform)"
# =============================================================================
# VPC, subnets, ALB, two target groups, two listeners, ECS, CodeDeploy, IAM,
# the GitHub OIDC trust, CloudWatch alarms, SNS and the dashboard.
pushd "$TF_DIR" > /dev/null
if [[ -n "$ALERT_EMAIL" ]]; then
    info "alarms will be emailed to $ALERT_EMAIL (confirm the email AWS sends you)"
    terraform apply -auto-approve -input=false -var "alert_email=$ALERT_EMAIL" > /dev/null 2>&1 || die "terraform apply failed"
else
    terraform apply -auto-approve -input=false > /dev/null 2>&1 || die "terraform apply failed"
fi

APP_URL=$(terraform output -raw app_url 2>/dev/null)
TEST_URL=$(terraform output -raw test_url 2>/dev/null)
ROLE_ARN=$(terraform output -raw github_actions_role_arn 2>/dev/null)
DASH_URL=$(terraform output -raw cloudwatch_dashboard_url 2>/dev/null)
LOG_GROUP=$(terraform output -raw log_group_name 2>/dev/null)
popd > /dev/null
ok "Infrastructure ready"
ok "App URL: $APP_URL"

# =============================================================================
step 5 "Telling GitHub which AWS role the pipeline may assume"
# =============================================================================
# NOTE: no AWS access key is ever stored in GitHub. The pipeline trades a
# short-lived GitHub identity token for temporary AWS credentials (OIDC).
pushd "$REPO_ROOT" > /dev/null
gh secret set AWS_ROLE_ARN --body "$ROLE_ARN" --repo "$GITHUB_REPO" || die "could not set the AWS_ROLE_ARN secret in GitHub"
ok "GitHub secret AWS_ROLE_ARN set successfully"

# =============================================================================
step 6 "Sending the code to GitHub (this is what starts CI/CD)"
# =============================================================================
BRANCH=$(git rev-parse --abbrev-ref HEAD)
if [[ "$BRANCH" != "main" ]]; then
    warn "You are on branch '$BRANCH', not 'main'. Only main does a production deploy."
fi

DIRTY=$(git status --porcelain)
if [[ -n "$DIRTY" ]]; then
    info "committing your local changes"
    git add -A
    git commit -q -m "Deploy via deploy.sh" || die "git commit failed"
    ok "Committed"
else
    info "working tree is clean, nothing new to commit"
fi

SHA=$(git rev-parse HEAD)

# Detect SSH alias from git remote URL
REMOTE_URL=$(git config --get remote.origin.url)
SSH_ALIAS=""
if [[ "$REMOTE_URL" =~ git@github-([a-z-]+): ]]; then
    SSH_ALIAS="${BASH_REMATCH[1]}"
    info "detected SSH alias: $SSH_ALIAS"
fi

# Validate SSH authentication before attempting push
if [[ -n "$SSH_ALIAS" ]]; then
    if ssh -T "git@github-$SSH_ALIAS" &> /dev/null; then
        : # SSH works, continue
    else
        EXIT_CODE=$?
        if [[ $EXIT_CODE -eq 1 ]]; then
            : # Exit code 1 from GitHub means auth succeeded (no shell access)
        else
            die "SSH authentication failed with git@github-$SSH_ALIAS (exit code: $EXIT_CODE). Check your SSH keys and SSH config."
        fi
    fi
    info "SSH authentication verified with git@github-$SSH_ALIAS"
fi

set +e
git push origin "$BRANCH" 2>&1
PUSH_EXIT=$?
set -e

if [[ $PUSH_EXIT -ne 0 ]]; then
    warn "Git push failed"
    warn "Remote URL: $REMOTE_URL"
    if [[ -n "$SSH_ALIAS" ]]; then
        warn "SSH alias: github-$SSH_ALIAS"
        warn "Troubleshooting:"
        warn "  1. Check SSH connectivity: ssh -vT git@github-$SSH_ALIAS"
        warn "  2. Check SSH keys: ssh-add -l"
        warn "  3. Verify repository access: gh repo view $GITHUB_REPO"
    fi
    die "git push failed (exit code: $PUSH_EXIT). Cannot proceed with CI/CD. Address the error above and try again."
fi
ok "Pushed ${SHA:0:7} to origin/$BRANCH"

# =============================================================================
step 7 "Watching the GitHub Actions pipeline"
# =============================================================================
# Find the run for the commit we just pushed. If the remote already had this
# commit, no run starts on its own - so we start one by hand.
RUN=""
for i in {1..12}; do
    if RUN=$(gh run list --repo "$GITHUB_REPO" --branch "$BRANCH" --limit 10 --json databaseId,headSha,status,conclusion -q ".[] | select(.headSha == \"$SHA\") | .databaseId" 2>/dev/null | head -1); then
        [[ -n "$RUN" ]] && break
    fi
    sleep 5
done

if [[ -z "$RUN" ]]; then
    info "no run started automatically (nothing new to build) - starting one manually"
    gh workflow run deploy.yml --repo "$GITHUB_REPO" --ref "$BRANCH"
    sleep 10
    for i in {1..12}; do
        if RUN=$(gh run list --repo "$GITHUB_REPO" --branch "$BRANCH" --limit 5 --json databaseId -q ".[0].databaseId" 2>/dev/null); then
            [[ -n "$RUN" ]] && break
        fi
        sleep 5
    done
fi

[[ -z "$RUN" ]] && die "Could not find a GitHub Actions run to watch. Check https://github.com/$GITHUB_REPO/actions"

ok "Run $RUN started:  https://github.com/$GITHUB_REPO/actions/runs/$RUN"
info "stages: test -> build -> push to ECR -> CodeDeploy blue-green -> smoke test"

CONCLUSION=""
for i in {1..60}; do
    r=$(gh run view "$RUN" --repo "$GITHUB_REPO" --json status,conclusion 2>/dev/null)
    status=$(echo "$r" | jq -r '.status')
    echo "         $(date +%H:%M:%S)  $status"
    if [[ "$status" == "completed" ]]; then
        CONCLUSION=$(echo "$r" | jq -r '.conclusion')
        break
    fi
    sleep 20
done

if [[ "$CONCLUSION" != "success" ]]; then
    warn "The pipeline did not succeed (conclusion: '$CONCLUSION')."
    warn "If CodeDeploy rolled back, that is the safety net working - the OLD version is still live."
    warn "See the logs:  gh run view $RUN --repo $GITHUB_REPO --log-failed"
    die "Pipeline failed"
fi
ok "Pipeline succeeded"
popd > /dev/null

# =============================================================================
step 8 "Confirming the blue-green swap that CodeDeploy just performed"
# =============================================================================
DEP=$(aws deploy list-deployments --application-name "$PROJECT_NAME-app" \
    --deployment-group-name "$PROJECT_NAME-dg" --region "$REGION" --profile "$AWS_PROFILE" \
    --query "deployments[0]" --output text 2>/dev/null || echo "")

if [[ -n "$DEP" && "$DEP" != "None" ]]; then
    STATUS=$(aws deploy get-deployment --deployment-id "$DEP" --region "$REGION" --profile "$AWS_PROFILE" \
        --query "deploymentInfo.status" --output text)
    ok "CodeDeploy $DEP -> $STATUS"
else
    info "no CodeDeploy deployment found yet"
fi

# =============================================================================
step 9 "Smoke-testing the live site"
# =============================================================================
HEALTHY=false
for i in {1..12}; do
    if code=$(curl -s -o /dev/null -w "%{http_code}" "$APP_URL/health"); then
        if [[ "$code" == "200" ]]; then
            HEALTHY=true
            break
        fi
    fi
    info "attempt $i/12: got HTTP $code, retrying in 5s"
    sleep 5
done

if [[ "$HEALTHY" != true ]]; then
    die "$APP_URL/health never returned 200"
fi
ok "/health   200"

METRICS=$(curl -s -o /dev/null -w "%{http_code}" "$APP_URL/metrics")
if [[ "$METRICS" != "200" ]]; then
    die "/metrics returned HTTP $METRICS - monitoring is broken"
fi
ok "/metrics  200"

INFO=$(curl -s "$APP_URL/api/info")
ok "live: $INFO"

# =============================================================================
step 10 "Everything is up. Here is your class."
# =============================================================================
ALARMS=$(aws cloudwatch describe-alarms --alarm-name-prefix "$PROJECT_NAME" --region "$REGION" \
    --profile "$AWS_PROFILE" --query "length(MetricAlarms)" --output text)

echo ""
echo "  THE APP"
echo "    page ................ $APP_URL"
echo "    health .............. $APP_URL/health"
echo "    info ................ $APP_URL/api/info"
echo "    metrics ............. $APP_URL/metrics"
echo "    slow (demo) ......... $APP_URL/api/slow"
echo "    error (demo) ........ $APP_URL/api/error"
echo "    green test listener . $TEST_URL"
echo ""
echo "  MONITORING ON AWS  ($ALARMS alarms)"
echo "    dashboard ........... $DASH_URL"
echo "    logs ................ https://$REGION.console.aws.amazon.com/cloudwatch/home?region=$REGION#logsV2:log-groups/log-group/%252Fecs%252F$PROJECT_NAME"
echo "    alarms .............. https://$REGION.console.aws.amazon.com/cloudwatch/home?region=$REGION#alarmsV2:"
echo "    tail logs here ...... aws logs tail $LOG_GROUP --follow --region $REGION --profile $AWS_PROFILE"
echo ""
echo "  THE PIPELINE"
echo "    this run ............ https://github.com/$GITHUB_REPO/actions/runs/$RUN"
echo "    all runs ............ https://github.com/$GITHUB_REPO/actions"
echo "    CodeDeploy .......... https://$REGION.console.aws.amazon.com/codesuite/codedeploy/applications/$PROJECT_NAME-app/deployment-groups/$PROJECT_NAME-dg?region=$REGION"
echo ""
echo "  THE MONITORING CLASS ON YOUR LAPTOP  (see MONITORING.md)"
echo "    docker compose --profile obs --profile load up --build"
echo "    Grafana ............. http://localhost:3000    (no login)"
echo "    Prometheus .......... http://localhost:9090"
echo "    Alertmanager ........ http://localhost:9093"
echo ""
echo "  WHEN CLASS IS OVER"
echo "    ./deploy.sh --destroy       (this costs about \$0.05/hour until you do)"
echo ""
ok "Done."
