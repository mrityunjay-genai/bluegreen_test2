# Documentation

**New user?** Start here: [05-setup-guide.md](05-setup-guide.md)

---

## Learning Path

**Start here (20 minutes):**
1. [05-setup-guide.md](05-setup-guide.md) — Step-by-step deployment guide

**Then understand (10 minutes each):**
2. [07-configuration.md](07-configuration.md) — The one file you customize
3. [06-oidc-explained.md](06-oidc-explained.md) — Why no AWS keys are stored
4. [00-project-overview.md](00-project-overview.md) — Architecture overview

**Setup details (5 minutes each):**
5. [01-prerequisites.md](01-prerequisites.md) — Tools you need
6. [04-aws-setup.md](04-aws-setup.md) — AWS configuration
7. [03-github-setup.md](03-github-setup.md) — GitHub setup

**Quick references:**
- [02-quick-start.md](02-quick-start.md) — TL;DR version
- [08-troubleshooting.md](08-troubleshooting.md) — Fix common errors

---

## Documentation Index

| Document | Purpose | Time |
|----------|---------|------|
| **[05-setup-guide.md](05-setup-guide.md)** | Complete walkthrough | 20 min |
| **[07-configuration.md](07-configuration.md)** | terraform/terraform.tfvars reference | 10 min |
| **[06-oidc-explained.md](06-oidc-explained.md)** | OIDC security | 10 min |
| [00-project-overview.md](00-project-overview.md) | Architecture & components | 15 min |
| [01-prerequisites.md](01-prerequisites.md) | Install tools | 10 min |
| [02-quick-start.md](02-quick-start.md) | Quick reference | 3 min |
| [03-github-setup.md](03-github-setup.md) | GitHub details | 5 min |
| [04-aws-setup.md](04-aws-setup.md) | AWS details | 5 min |
| [08-troubleshooting.md](08-troubleshooting.md) | Fix problems | As needed |

---

## Key Concepts

**Single configuration file:**
You ONLY edit: `terraform/terraform.tfvars`

**Everything else is automatic:**
- deploy.sh orchestrates the deployment
- Terraform creates all AWS resources
- GitHub Actions runs the pipeline
- CodeDeploy handles blue-green swap

**Zero downtime:**
- New version runs alongside old version
- Traffic switches only after health checks pass
- If new version fails, automatic rollback

**No credentials in GitHub:**
- Uses GitHub OIDC (see [06-oidc-explained.md](06-oidc-explained.md))
- Temporary tokens (1 hour expiration)
- Automatic rotation per deployment

---

## Quick Commands

```bash
# Deploy
export AWS_PROFILE=bluegreen
./deploy.sh --skip-tests

# View live app
# App URL is printed at the end of ./deploy.sh

# Check logs
aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen

# Delete everything
./deploy.sh --destroy
```

---

## For Teaching

Use [../FLOW.md](../FLOW.md) to explain the architecture and flow to students.

Use [../MONITORING.md](../MONITORING.md) for monitoring & observability lesson.
