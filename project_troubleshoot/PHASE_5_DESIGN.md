# Phase 5 Design: Documentation for New Users

**Goal**: Make the project usable by someone with NO prior knowledge  
**Principle**: Reinforce that `terraform/terraform.tfvars` is the ONLY file they edit  
**Audience**: Complete beginners, never deployed to AWS before

---

## Documentation Principles

### 1. Single Entry Point
Every instruction must reinforce:
- ✅ Users edit: `terraform/terraform.tfvars` ONLY
- ✗ Users do NOT edit: deploy.sh, Terraform files, workflows, app code

### 2. Progressive Complexity
- **Quick Start** (5 min): Just run commands
- **Setup Guide** (15 min): Understand what each step does
- **Detailed Guides**: Deep dives for specific topics

### 3. Real User Scenarios
- New user: Alice forks to alice/bluegreen_deployment
- Different AWS account: Bob uses account 123456789012
- Different region: Charlie deploys to eu-west-1
- Redeployment: Same user runs again later

### 4. Clear Error Messages
Every error should:
- Explain what went wrong
- Show the exact problem
- Give the fix

---

## Documentation Gaps (What to Create/Update)

### Current Docs (exist but need updates for Phases 1-4):
- docs/00-project-overview.md → Update for OIDC, Phases 1-4 changes
- docs/01-prerequisites.md → No changes needed (tools are same)
- docs/02-quick-start.md → **UPDATE: Show terraform.tfvars creation**
- docs/03-github-setup.md → Update: No manual secret setup (auto via deploy.sh)
- docs/04-aws-setup.md → Update: AWS profile setup (no credentials in GitHub)
- docs/08-troubleshooting.md → Add new troubleshooting for Phases 1-4

### New Docs to Create:
- docs/05-setup-guide.md → NEW: Step-by-step setup for new users
- docs/06-oidc-explained.md → NEW: Explain GitHub OIDC (why, how, benefits)
- docs/07-configuration.md → NEW: Configuration explained (terraform.tfvars)
- docs/README.md → Update: Point to new guides

---

## Content Structure

### docs/README.md (Update)
**Current**: Table of contents  
**New**: 
- Add link to 05-setup-guide.md (NEW: main entry point for new users)
- Add link to 06-oidc-explained.md (NEW: security explanation)
- Add link to 07-configuration.md (NEW: configuration reference)
- Reorganize learning path

### docs/05-setup-guide.md (NEW - Main Entry Point)
**For**: Someone who just forked the repo  
**Flow**:
1. Prerequisites checklist (5 min)
2. Configure AWS profile (5 min)
3. Configure GitHub (2 min)
4. Create terraform.tfvars (3 min) - Interactive or manual
5. Deploy (automated) (12 min)
6. Verify it works (2 min)
7. What to do next

**Key Message**: "Only edit terraform/terraform.tfvars"

### docs/06-oidc-explained.md (NEW)
**For**: Users asking "Why does it need AWS_ROLE_ARN?" or "What is OIDC?"  
**Content**:
- What is GitHub OIDC (simple explanation)
- Why it's better than AWS keys
- How it works (diagram + text)
- How deploy.sh uses it
- Security benefits
- No manual IAM setup needed

### docs/07-configuration.md (NEW)
**For**: Users who need to customize beyond terraform.tfvars  
**Content**:
- terraform.tfvars syntax explained
- Each variable explained
- Examples
- What you CAN'T change (and why)
- Common customizations

### docs/02-quick-start.md (UPDATE)
**Current**: Old instructions  
**New**:
- Use --create-tfvars flag (new)
- Show terraform.tfvars creation
- Remove manual secret setup (now automatic)
- Update expected output

### docs/03-github-setup.md (UPDATE)
**Current**: Manual secret setup  
**New**:
- Explain deploy.sh sets AWS_ROLE_ARN automatically
- Remove manual gh secret set command
- Explain OIDC (link to docs/06-oidc-explained.md)
- No passwords/keys to store

### docs/04-aws-setup.md (UPDATE)
**Current**: AWS configuration  
**New**:
- aws configure --profile bluegreen
- No special IAM role setup (Terraform creates it)
- Explain temporary credentials from OIDC

### docs/08-troubleshooting.md (UPDATE)
**Add**:
- "terraform/terraform.tfvars not found" → Run `./deploy.sh --create-tfvars`
- "github_repo invalid format" → Check terraform.tfvars syntax
- "OIDC role does not trust this repo" → Verify github_repo matches git remote
- "Configuration validation failed" → Run `./scripts/validate-config.sh` to debug

---

## User Journeys (Document These)

### Journey 1: Alice's First Deploy
```
1. Fork repo
2. Clone locally
3. Run: ./deploy.sh --create-tfvars
   → Detects: github.com/alice/bluegreen_deployment
   → Asks: AWS region? [us-east-2]
   → Creates: terraform/terraform.tfvars
4. Run: ./deploy.sh --skip-tests
   → Loads configuration
   → Validates
   → Creates infrastructure
   → Sets GitHub secret
   → Pushes code
   → Watches deployment
   ✓ Done
```

Document in: docs/05-setup-guide.md

### Journey 2: Bob's Different Account & Region
```
1. Fork repo
2. Clone locally
3. Run: cp terraform/terraform.tfvars.example terraform/terraform.tfvars
4. vim terraform/terraform.tfvars
   - Set: github_repo = "bob-org/bluegreen_deployment"
   - Set: aws_region = "eu-west-1"
5. Run: ./deploy.sh --skip-tests
   → Works with different account & region
   ✓ Done
```

Document in: docs/05-setup-guide.md

### Journey 3: Charlie's Redeployment
```
1. Make changes to code
2. git commit + git push
3. Run: ./deploy.sh --skip-tests
   → Reads existing terraform.tfvars
   → Terraform only updates what changed
   → Fast redeployment
   ✓ Done
```

Document in: docs/08-troubleshooting.md (Redeployment section)

---

## Key Messages (Repeat Everywhere)

### Message 1: Single Configuration File
**Location**: docs/README.md, docs/05-setup-guide.md, docs/07-configuration.md  
**Text**:
> You only edit **one file**: `terraform/terraform.tfvars`  
> Everything else is automatic.

### Message 2: No Code Editing
**Location**: docs/05-setup-guide.md, docs/02-quick-start.md  
**Text**:
> Do NOT edit:
> - deploy.sh
> - Terraform files
> - GitHub Actions workflow
> - App code
>
> Only edit: terraform/terraform.tfvars

### Message 3: OIDC is Automatic
**Location**: docs/03-github-setup.md, docs/06-oidc-explained.md  
**Text**:
> No AWS keys are stored in GitHub.  
> No manual secret setup needed.  
> deploy.sh automatically sets up GitHub OIDC.

### Message 4: Works for Anyone
**Location**: docs/README.md, docs/00-project-overview.md  
**Text**:
> This project works for:
> - Any GitHub repository (you can fork it)
> - Any AWS account (yours, your company's, etc.)
> - Any AWS region (Ohio, Ireland, Tokyo, etc.)
> - Without editing any code

---

## Documentation Map (Updated Flow)

```
README.md
  ├─ Quick Deploy (for people who've done it before)
  ├─ What is Blue-Green? (high level)
  └─ 📖 Documentation
      ├─ docs/README.md (Table of Contents)
      │   ├─ 00-project-overview.md (Architecture)
      │   ├─ 01-prerequisites.md (Tools to install)
      │   ├─ 05-setup-guide.md ⭐ NEW - Start here for new users
      │   ├─ 02-quick-start.md (Updated)
      │   ├─ 03-github-setup.md (Updated)
      │   ├─ 04-aws-setup.md (Updated)
      │   ├─ 06-oidc-explained.md ⭐ NEW - Understand OIDC
      │   ├─ 07-configuration.md ⭐ NEW - Customize terraform.tfvars
      │   └─ 08-troubleshooting.md (Updated)
      │
      └─ FLOW.md (Teaching material - architecture flow)
```

---

## Specific Updates Needed

### README.md (Root Level)
- [ ] Update Quick Deploy section (remove AWS_PROFILE export, it's in terraform.tfvars)
- [ ] Update "What you must set up" section
- [ ] Add link to docs/05-setup-guide.md prominently
- [ ] Update prerequisites to mention terraform.tfvars creation

### docs/README.md
- [ ] Add docs/05-setup-guide.md as first learning resource
- [ ] Add docs/06-oidc-explained.md
- [ ] Add docs/07-configuration.md
- [ ] Update learning path: now starts with setup-guide, not prerequisites
- [ ] Add "New User?" section pointing to setup-guide

### docs/05-setup-guide.md (NEW)
- [ ] Prerequisites checklist
- [ ] AWS profile setup (aws configure --profile bluegreen)
- [ ] GitHub login (gh auth login)
- [ ] Clone & fork instructions
- [ ] --create-tfvars interactive flow OR manual copy + edit
- [ ] Expected output at each step
- [ ] What to do after successful deployment
- [ ] Verification (visit app URL, check GitHub Actions)

### docs/06-oidc-explained.md (NEW)
- [ ] Simple explanation of GitHub OIDC
- [ ] Diagram: "GitHub → OIDC Token → AWS → Temporary Credentials"
- [ ] Why it's better than stored AWS keys
- [ ] Why deploy.sh sets AWS_ROLE_ARN secret
- [ ] Why Terraform creates the IAM role
- [ ] "What could go wrong" section

### docs/07-configuration.md (NEW)
- [ ] terraform.tfvars syntax (HCL format)
- [ ] Each variable explained:
  - github_repo (REQUIRED)
  - aws_region (OPTIONAL, default: us-east-2)
  - project_name (OPTIONAL, auto-derived)
  - desired_count (OPTIONAL)
  - alert_email (OPTIONAL)
- [ ] Example configurations
- [ ] What happens when you change each variable
- [ ] Terraform outputs (after deploy)

### docs/02-quick-start.md
- [ ] Add step for creating terraform.tfvars (--create-tfvars flag)
- [ ] Remove manual GitHub secret setup (now automatic)
- [ ] Update expected output
- [ ] Add "What to do after deployment succeeds"

### docs/03-github-setup.md
- [ ] Remove: "Create AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY secrets manually"
- [ ] Add: "deploy.sh automatically sets AWS_ROLE_ARN secret"
- [ ] Explain OIDC benefits (link to docs/06-oidc-explained.md)
- [ ] Remove: manual secret creation steps

### docs/04-aws-setup.md
- [ ] Update prerequisites to show Phases 1-4 changes don't affect setup
- [ ] Add note: "Terraform creates all IAM roles automatically"
- [ ] Add note: "OIDC role created by Terraform, not manually"

### docs/08-troubleshooting.md
- [ ] Add: "terraform/terraform.tfvars not found"
  - Solution: Run `./deploy.sh --create-tfvars`
- [ ] Add: "Configuration validation failed"
  - Solution: Run `./scripts/validate-config.sh` to see errors
- [ ] Add: "OIDC role does not trust this repository"
  - Solution: Check github_repo in terraform.tfvars matches git remote
- [ ] Add: "Variables from phases 1-4" section explaining changes
- [ ] Add: "How to troubleshoot configuration issues" section

---

## Documentation Success Criteria

✓ A new user can read docs/05-setup-guide.md and deploy successfully  
✓ No instruction says "edit deploy.sh" or "edit terraform files"  
✓ Every mention of configuration points to terraform.tfvars  
✓ OIDC is explained, not assumed knowledge  
✓ All user journeys documented (interactive, manual, redeployment)  
✓ Common errors documented with solutions  
✓ No outdated information remains  

---

## Implementation Order

1. Create docs/05-setup-guide.md (NEW - Main entry point)
2. Create docs/06-oidc-explained.md (NEW - Educational)
3. Create docs/07-configuration.md (NEW - Reference)
4. Update docs/02-quick-start.md (Remove outdated steps)
5. Update docs/03-github-setup.md (Explain automatic setup)
6. Update docs/04-aws-setup.md (Add notes about Terraform automation)
7. Update docs/08-troubleshooting.md (Add new error types)
8. Update docs/README.md (Reorder learning path)
9. Update README.md (Root level - point to new guides)

---

**Phase 5 Ready**: Design complete and approved  
**Implementation**: Can proceed to documentation creation

Approve design to continue?
