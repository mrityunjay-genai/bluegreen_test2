# Documentation

Complete guide for understanding, deploying, and maintaining this blue-green deployment system.

## Quick Navigation

**New to this project?** Start here:
- **[00-project-overview.md](00-project-overview.md)** — Architecture and how blue-green deployments work
- **[01-prerequisites.md](01-prerequisites.md)** — Install required tools (5 minutes)
- **[02-quick-start.md](02-quick-start.md)** — Deploy in 30 minutes

**Having issues?** Go here:
- **[08-troubleshooting.md](08-troubleshooting.md)** — Common errors and solutions

## Full Documentation Index

| Document | Purpose |
|----------|---------|
| [00-project-overview.md](00-project-overview.md) | Architecture, components, 36 resources, deployment flow |
| [01-prerequisites.md](01-prerequisites.md) | Install tools, configure AWS, verify everything works |
| [02-quick-start.md](02-quick-start.md) | Deploy in 30 minutes, verify deployment, run demo |
| [03-github-setup.md](03-github-setup.md) | GitHub repository, secrets, SSH auth, workflow customization |
| [04-aws-setup.md](04-aws-setup.md) | AWS account, IAM permissions, region setup, cost estimation |
| [05-terraform-customization.md](05-terraform-customization.md) | Customize resource names, subnets, instance types |
| [06-oidc-setup.md](06-oidc-setup.md) | Keyless GitHub OIDC authentication, trust policies |
| [07-monitoring.md](07-monitoring.md) | CloudWatch logs, alarms, dashboards, local monitoring |
| [08-troubleshooting.md](08-troubleshooting.md) | Common errors, diagnosis, recovery, prevention |
| [09-common-errors.md](09-common-errors.md) | Error catalog by symptom |
| [10-maintenance.md](10-maintenance.md) | Redeploy, update dependencies, clean up |

## By Role

**DevOps Engineers:**
- [00-project-overview.md](00-project-overview.md) — Understand the architecture
- [04-aws-setup.md](04-aws-setup.md) — Configure AWS resources
- [05-terraform-customization.md](05-terraform-customization.md) — Customize infrastructure
- [06-oidc-setup.md](06-oidc-setup.md) — Set up keyless auth
- [10-maintenance.md](10-maintenance.md) — Keep it running

**Software Engineers:**
- [02-quick-start.md](02-quick-start.md) — Deploy and test
- [03-github-setup.md](03-github-setup.md) — Understand GitHub Actions
- [07-monitoring.md](07-monitoring.md) — Monitor your app
- [08-troubleshooting.md](08-troubleshooting.md) — Fix problems

**Site Reliability Engineers:**
- [00-project-overview.md](00-project-overview.md) — Understand the system
- [07-monitoring.md](07-monitoring.md) — Set up monitoring
- [08-troubleshooting.md](08-troubleshooting.md) — Respond to incidents
- [10-maintenance.md](10-maintenance.md) — Maintain at scale

## Deployment Checklists

### First-Time Setup (Complete)

- ✅ [01-prerequisites.md](01-prerequisites.md) — Install 6 tools
- ✅ [03-github-setup.md](03-github-setup.md) — Create GitHub repo
- ✅ [04-aws-setup.md](04-aws-setup.md) — Configure AWS
- ✅ [02-quick-start.md](02-quick-start.md) — Deploy

### First-Time Setup (Custom)

- ✅ [01-prerequisites.md](01-prerequisites.md) — Install 6 tools
- ✅ [03-github-setup.md](03-github-setup.md) — Create GitHub repo
- ✅ [04-aws-setup.md](04-aws-setup.md) — Configure AWS
- ✅ [05-terraform-customization.md](05-terraform-customization.md) — Customize infrastructure
- ✅ [06-oidc-setup.md](06-oidc-setup.md) — Optional: set up OIDC
- ✅ [02-quick-start.md](02-quick-start.md) — Deploy

### Redeploy Existing

```bash
export AWS_PROFILE=bluegreen
./deploy.sh --skip-tests
```

See [02-quick-start.md](02-quick-start.md) or [10-maintenance.md](10-maintenance.md)

### Troubleshoot Deployment

1. Check error message
2. Search [08-troubleshooting.md](08-troubleshooting.md)
3. Run suggested fix
4. Redeploy

### Monitor Production

```bash
# Real-time logs
aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen

# View dashboard
# https://us-east-2.console.aws.amazon.com/cloudwatch/home?region=us-east-2#dashboards:name=bluegreen-overview

# Check alarms
aws cloudwatch describe-alarms --region us-east-2 --profile bluegreen
```

See [07-monitoring.md](07-monitoring.md)

### Destroy Everything

```bash
export AWS_PROFILE=bluegreen
./deploy.sh --destroy
```

See [10-maintenance.md](10-maintenance.md)

## Commands Reference

| Task | Command |
|------|---------|
| Deploy | `export AWS_PROFILE=bluegreen && ./deploy.sh --skip-tests` |
| Destroy | `export AWS_PROFILE=bluegreen && ./deploy.sh --destroy` |
| Run tests | `pytest -v` |
| View logs | `aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen` |
| Check health | `curl http://[alb-url]/health` |
| View dashboard | `terraform -chdir=terraform output cloudwatch_dashboard_url` |
| View app URL | `terraform -chdir=terraform output app_url` |

## Learning Path

1. **Understand the concept** (15 min)
   - Read [00-project-overview.md](00-project-overview.md)
   - Watch the architecture diagrams

2. **Set up your machine** (30 min)
   - Follow [01-prerequisites.md](01-prerequisites.md)
   - Verify all tools work

3. **Deploy the app** (30 min)
   - Follow [02-quick-start.md](02-quick-start.md)
   - See it live

4. **Understand GitHub** (20 min)
   - Read [03-github-setup.md](03-github-setup.md)
   - Watch the pipeline run

5. **Understand AWS** (30 min)
   - Read [04-aws-setup.md](04-aws-setup.md)
   - Explore AWS Console

6. **Demo zero-downtime deployment** (10 min)
   - Change `APP_COLOR` in workflow
   - Watch it deploy with zero downtime

7. **Monitor the app** (15 min)
   - Read [07-monitoring.md](07-monitoring.md)
   - View logs and dashboard

8. **Learn from errors** (20 min)
   - Read [08-troubleshooting.md](08-troubleshooting.md)
   - Understand common failures

**Total learning time: ~2.5 hours**

## Document Status

- ✅ 00-project-overview.md — Complete
- ✅ 01-prerequisites.md — Complete
- ✅ 02-quick-start.md — Complete
- ✅ 03-github-setup.md — Complete
- ✅ 04-aws-setup.md — Complete
- ⏳ 05-terraform-customization.md — Coming soon
- ⏳ 06-oidc-setup.md — Coming soon
- ✅ 07-monitoring.md — Exists (MONITORING.md)
- ✅ 08-troubleshooting.md — Complete
- ⏳ 09-common-errors.md — Coming soon
- ⏳ 10-maintenance.md — Coming soon

## Questions?

If a document doesn't answer your question:
1. Search [08-troubleshooting.md](08-troubleshooting.md)
2. Check AWS Console for resource state
3. Enable verbose logging: `export TF_LOG=DEBUG`
4. Check GitHub Actions logs: `gh run view [run-id] --log`
5. Check ECS logs: `aws logs tail /ecs/bluegreen --follow --region us-east-2 --profile bluegreen`
