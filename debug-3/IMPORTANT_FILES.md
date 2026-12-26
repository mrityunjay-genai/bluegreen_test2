# Critical Files for Blue-Green Deployment

## Tier 1: Must Understand (Read First)

### 1. **terraform/main.tf** ⭐ (Most Important)
- **What:** AWS infrastructure definition (36 resources)
- **Lines:** ~550 lines
- **Key sections:**
  - Lines 10-85: Networking (VPC, subnets, route tables)
  - Lines 100-160: Security groups (ALB SG, ECS SG)
  - Lines 175-300: Load balancer + target groups (THE BLUE-GREEN MAGIC)
  - Lines 310-350: ECR registry
  - Lines 360-430: IAM roles (ECS execution, CodeDeploy, GitHub OIDC)
  - Lines 440-520: ECS cluster, task definition, service
  - Lines 530-600: CodeDeploy configuration
  - Lines 610-680: Monitoring (optional)
- **Why:** Entire infrastructure defined here; understand resource dependencies
- **Line 465-475:** OIDC trust policy (the OIDC fix goes here)
- **Action items:**
  - [ ] Understand why target groups are called "blue" and "green"
  - [ ] Find the health check configuration (line ~411-418)
  - [ ] Find where `ignore_changes = [default_action]` is (line ~458-460)
  - [ ] Understand why both listeners depend on both TGs

### 2. **.github/workflows/deploy.yml** ⭐ (Second Most Important)
- **What:** GitHub Actions CI/CD pipeline
- **Lines:** ~170 lines
- **Key sections:**
  - Line 1-66: Trigger conditions (which branches deploy?)
  - Line 67-90: First job (test - runs on all branches)
  - Line 91-180: Second job (deploy - only on main/test)
    - Lines 97-125: AWS OIDC login
    - Lines 126-152: Configuration loading (the fix location)
    - Lines 153-173: Docker build & push (ECR token fix location)
    - Lines 174-200: Task definition rendering
    - Lines 201-209: Blue-green deployment via CodeDeploy
    - Lines 210-220: Smoke tests
- **Why:** Orchestrates the entire deployment pipeline
- **Action items:**
  - [ ] Find where `role-to-assume` is set (line ~120)
  - [ ] Understand the 2-job dependency (line ~98 `needs: test`)
  - [ ] Find where ECR credentials are obtained (line ~167)
  - [ ] Understand what `steps.terraform.outputs.*` does (lines 126-152)

### 3. **terraform/variables.tf**
- **What:** Input variables and their defaults
- **Lines:** ~90 lines
- **Key variables:**
  - `github_repo` (required): "owner/repo" format
  - `aws_region`: defaults to "us-east-2"
  - `project_name`: auto-derived if not set
  - `app_color`: "blue" or "green" (demo switch)
  - `container_port`: 8000
  - `desired_count`: 2 (number of tasks)
- **Locals (derived values):**
  - `project_name_final`: Either explicit or derived from github_repo
  - `github_owner`: Split from github_repo
  - `github_repo_name`: Split from github_repo
- **Why:** Shows all configuration points and defaults
- **Action items:**
  - [ ] Understand the locals (lines 70-80)
  - [ ] See how `github_repo` is validated (lines 11-14)

### 4. **terraform/terraform.tfvars** (or .tfvars.example)
- **What:** Actual configuration values (the ONLY file users edit)
- **Example values:**
  ```hcl
  github_repo = "mrityunjay-genai/bluegreen_test2"
  aws_region = "us-east-2"
  project_name = "bluegreen-test2"
  app_color = "blue"
  ```
- **Why:** This is the input to terraform; determines resource names
- **Action items:**
  - [ ] Verify github_repo matches actual repository
  - [ ] Verify aws_region is accessible
  - [ ] Project name determines ALL resource naming

### 5. **app/main.py** ⭐ (Application Code)
- **What:** FastAPI application with health checks
- **Key endpoints:**
  - `GET /`: Main page (renders index.html with app_color)
  - `GET /health`: Health check (ALB uses this to decide rollback!)
  - `GET /metrics`: Prometheus metrics
- **Why:** Health check is the ENTIRE rollback mechanism
- **Action items:**
  - [ ] Find the `/health` endpoint (should return 200 OK)
  - [ ] Understand what makes it return non-200 (would trigger rollback)
  - [ ] Find where `APP_COLOR` is read (from environment)
  - [ ] Understand the app never actually "fails" - health check decides fate

---

## Tier 2: Understand Mechanics (Read Second)

### 6. **appspec.yaml**
- **What:** CodeDeploy deployment specification
- **Lines:** 10 lines (very short)
- **What it does:** Tells CodeDeploy WHICH ECS service to update
- **Why:** CodeDeploy uses this to know which ALB traffic to shift
- **Action items:**
  - [ ] See how it references `<TASK_DEFINITION>` (gets replaced by pipeline)
  - [ ] Understand it specifies container name "app" on port 8000

### 7. **deploy.sh** (or deploy.ps1)
- **What:** One-command local deployment script
- **What it does:**
  - Step 0: Validates tools and AWS/GitHub credentials
  - Step 1: Runs pytest (never deploy untested code!)
  - Step 2: Creates ECR repository (terraform targeted)
  - Step 3: Builds Docker image and pushes to ECR
  - Step 4: Creates all AWS infrastructure (terraform apply)
  - Step 5: Sets GitHub OIDC secret
  - Step 6: Pushes code to GitHub (triggers CI/CD!)
  - Step 7-9: Watches the pipeline and smoke tests
- **Why:** Fully automated, end-to-end, can be re-run safely
- **Key flag:** `--skip-tests` speeds up iterative development
- **Action items:**
  - [ ] Understand it's written to be idempotent (safe to re-run)
  - [ ] Find where it reads terraform.tfvars (lines 174-179)
  - [ ] Find where it triggers CodeDeploy indirectly (via git push)

### 8. **Dockerfile**
- **What:** Container image specification
- **Key points:**
  - Uses `python:3.12-slim` base image
  - Installs requirements from `requirements.txt`
  - Exposes port 8000
  - Runs as non-root user `appuser`
- **Why:** Docker image is what runs in ECS
- **Action items:**
  - [ ] Verify the image is small (slim) for fast push
  - [ ] Check port 8000 matches container_port in terraform

### 9. **scripts/validate-config.sh**
- **What:** Validation script run before deployment
- **Checks:**
  - terraform.tfvars exists
  - github_repo format is valid (owner/repo)
  - Git remote matches terraform.tfvars
  - Terraform files are valid
  - Deploy.sh doesn't source terraform.tfvars (would execute HCL!)
  - Workflow loads Terraform outputs dynamically
- **Why:** Prevents common configuration mistakes
- **Action items:**
  - [ ] Run it: `./scripts/validate-config.sh`
  - [ ] It must pass before deployment

### 10. **scripts/smoke-test.sh**
- **What:** Post-deployment validation
- **Tests:**
  - GET / returns 200
  - GET /health returns 200
  - GET /metrics returns 200
- **Why:** Quick verification that deployment worked
- **Action items:**
  - [ ] Understand it's run AFTER CodeDeploy completes
  - [ ] It must pass or the entire deployment is marked failed

---

## Tier 3: Understand Details (Read Third)

### 11. **terraform/outputs.tf**
- **What:** Terraform outputs displayed after apply
- **Key outputs:**
  - `app_url`: The production ALB URL (:80)
  - `test_url`: The test/green ALB URL (:9000)
  - `github_actions_role_arn`: Role for GitHub Actions to assume
  - `ecr_repository_url`: Where to push Docker images
  - `codedeploy_app_name`: CodeDeploy application name
- **Why:** Provides links and configuration after infrastructure created
- **Action items:**
  - [ ] Run: `terraform -chdir=terraform output` to see current values

### 12. **terraform/monitoring.tf**
- **What:** CloudWatch alarms and dashboards (optional)
- **Resources:**
  - 5 CloudWatch alarms (high CPU, 5xx errors, etc.)
  - SNS topic for email notifications
  - CloudWatch dashboard
  - Log metric filter for ERROR-level logs
- **Why:** Production observability (not critical for understanding deployment)
- **Action items:**
  - [ ] This is optional; you can study later
  - [ ] It's self-contained; removing it wouldn't break deployment

### 13. **requirements.txt**
- **What:** Python package dependencies
- **Key packages:**
  - `fastapi==0.115.6`: Web framework
  - `uvicorn[standard]==0.34.0`: ASGI server
  - `prometheus-client==0.21.1`: Metrics
  - `jinja2==3.1.5`: HTML templating
- **Why:** Docker image installs these packages
- **Action items:**
  - [ ] Any new Python dependency goes here
  - [ ] Update then rebuild and redeploy

### 14. **requirements-dev.txt**
- **What:** Development-only dependencies
- **Key packages:**
  - `pytest`: Testing framework
  - Everything in requirements.txt
- **Why:** GitHub Actions installs this to run tests
- **Action items:**
  - [ ] Add test dependencies here (not requirements.txt)

### 15. **tests/test_app.py** and **tests/test_observability.py**
- **What:** Pytest test suite (11 tests total)
- **Coverage:**
  - Application endpoints
  - Health check
  - Metrics
  - Observability features
- **Why:** Tests run before every deployment; broken tests block deployment
- **Action items:**
  - [ ] Run locally: `pytest -v`
  - [ ] All tests must pass before git push

### 16. **app/templates/index.html** and **app/static/style.css**
- **What:** Web UI
- **Demo:** Shows `APP_COLOR` (blue or green) for visual blue-green verification
- **Why:** Lets you see the color change when deployment completes
- **Action items:**
  - [ ] This is the visual proof of deployment success

### 17. **app/observability.py**
- **What:** Logging, metrics, request tracing
- **Features:**
  - Structured JSON logging
  - Prometheus metrics
  - Request ID tracking
- **Why:** Production observability in the app layer
- **Action items:**
  - [ ] This is bonus material; deploy works without it

---

## Tier 4: Reference (Read As Needed)

### 18. **README.md**
- Complete user guide
- Good for understanding overall flow from user perspective

### 19. **FLOW.md**
- End-to-end narrative of one deployment
- Good for teaching/explaining to others

### 20. **docs/06-oidc-explained.md**
- Deep dive into GitHub OIDC
- Understanding the authentication mechanism

### 21. **docs/05-setup-guide.md**
- Step-by-step setup instructions
- Good for new users

### 22. **.terraform.lock.hcl**
- Terraform provider version lock file
- DON'T edit manually; let Terraform manage it

---

## File Edit Priority (If You Need To Fix Something)

### Critical (Must Understand Before Editing)

1. **terraform/main.tf** lines 465-475 (OIDC Trust Policy)
   - Current: Accepts only classic format
   - Fix: Accept both classic AND immutable formats
   - Risk: HIGH - if wrong, GitHub auth fails

2. **.github/workflows/deploy.yml** lines 126-173 (Configuration & ECR Push)
   - Current: Derives config, refreshes ECR credentials
   - Risk: HIGH - if wrong, pipeline hangs or fails

3. **terraform/variables.tf** (Never edit values, only constraints)
   - Add validation if new variables needed
   - Risk: MEDIUM - validation errors block apply

### Important (Understand Before Editing)

4. **app/main.py** (Application endpoints)
   - Edit: Add features, fix bugs
   - Don't break: `/health` endpoint (it controls rollback!)
   - Risk: MEDIUM - broken app still deploys, then rolls back

5. **Dockerfile** (Build configuration)
   - Edit: Add packages, change base image
   - Don't: Break the image (use multi-stage build if adding complexity)
   - Risk: MEDIUM - bad image won't deploy

6. **terraform/terraform.tfvars** (The only file users should edit)
   - Edit: github_repo, aws_region, app_color
   - Don't: Change terraform code to match (change tfvars instead)
   - Risk: HIGH - wrong values deploy to wrong AWS account!

### Lower Priority (Can Edit Freely)

7. **scripts/validate-config.sh** (Pre-deployment checks)
   - Add more validations as needed
   - Risk: LOW - only blocks bad config (which is good)

8. **tests/test_app.py** (Test coverage)
   - Add more tests as app grows
   - Risk: LOW - only helps catch bugs

9. **app/templates/index.html** (UI)
   - Edit: Change styling, layout
   - Risk: LOW - doesn't affect deployment

10. **docs/** (Documentation)
    - Edit: Keep guides updated
    - Risk: NONE - doesn't affect deployment

---

## Reading Order for Complete Understanding

```
START HERE:
1. README.md (5 min)        ← What is this project?
2. FLOW.md (10 min)         ← How does one deployment work?

UNDERSTAND MECHANICS:
3. Architecture section above (15 min)
4. terraform/main.tf (30 min)   ← Understand resources + dependencies
5. .github/workflows/deploy.yml (15 min) ← Understand CI/CD pipeline

UNDERSTAND THE FIX:
6. OIDC Trust Policy explanation (5 min)
7. Configuration loading approach (5 min)
8. ECR token timing issue (5 min)

DEEP DIVE:
9. app/main.py (10 min)
10. Dockerfile (5 min)
11. terraform/variables.tf (5 min)
12. appspec.yaml (2 min)
13. scripts/validate-config.sh (5 min)
14. tests/test_app.py (10 min)

OPTIONAL:
15. docs/06-oidc-explained.md ← OIDC deep dive
16. docs/05-setup-guide.md ← User setup perspective
17. app/observability.py ← Production observability

TOTAL TIME: ~2 hours for complete understanding
```

---

## Critical Assumptions

These are the assumptions the code makes:

```
Infrastructure:
✓ AWS region is us-east-2 (editable in terraform.tfvars)
✓ ALB will be in public subnets
✓ Tasks run in public subnets (can pull ECR images)
✓ Security groups allow ALB → ECS traffic
✓ ECR image scanning is enabled

Deployment:
✓ Application listens on port 8000
✓ Health check endpoint exists: GET /health
✓ Health check returns 200 OK when healthy
✓ Health check takes <5 seconds
✓ Application has no startup delay

GitHub:
✓ Repository is on github.com (not enterprise)
✓ GitHub org supports OIDC (created 2023+)
✓ main branch exists
✓ GitHub Actions is enabled

Terraform:
✓ State is local (not remote S3 backend)
✓ No existing resources with same names
✓ AWS CLI is configured with valid credentials
✓ User has permissions to create all resources

Break any assumption and deployment may fail!
```

---

## Quick Reference: Resource Names

All resource names are DERIVED from `project_name`:

```
Input (terraform.tfvars):
  project_name = "bluegreen-test2"

Output (all resources named with this):
  VPC: bluegreen-test2-vpc
  ALB: bluegreen-test2-alb
  ECS Cluster: bluegreen-test2-cluster
  ECS Service: bluegreen-test2-service
  ECS Task Def: bluegreen-test2-task
  CodeDeploy App: bluegreen-test2-app
  CodeDeploy Group: bluegreen-test2-dg
  IAM Roles: bluegreen-test2-ecs-execution-role, etc
  ECR Repo: bluegreen-test2
  CloudWatch Log Group: /ecs/bluegreen-test2
  Alarms: bluegreen-test2-cpu-high, etc

If changing project_name:
→ ALL resources get new names
→ OLD resources become orphaned
→ Must manually delete old resources or use terraform destroy
```

---

## File Checklist Before Deployment

```bash
# REQUIRED - Must exist and be valid
☐ terraform/terraform.tfvars       (config)
☐ app/main.py                      (app code)
☐ app/templates/index.html         (UI)
☐ Dockerfile                       (image spec)
☐ requirements.txt                 (dependencies)
☐ appspec.yaml                     (CodeDeploy spec)
☐ .github/workflows/deploy.yml     (CI/CD)

# REQUIRED - Must be correct
☐ All tests pass (pytest -v)
☐ Docker builds locally (docker build .)
☐ Config validates (./scripts/validate-config.sh)
☐ GitHub OIDC is configured
☐ AWS credentials are valid
☐ GitHub SSH keys are setup

# OPTIONAL but helpful
☐ README.md updated
☐ FLOW.md describes current implementation
☐ docs/ updated with any changes

# BEFORE GIT PUSH - Final check
☐ Local docker image runs: docker run -p 8000:8000 image
☐ Health check passes: curl http://localhost:8000/health (200)
☐ All tests pass: pytest -v
☐ All secrets are out of git: (git diff shows no secrets)
☐ Commit message is descriptive
```
