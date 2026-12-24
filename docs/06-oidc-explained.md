# GitHub OIDC: Why No AWS Keys Are Stored

**Why read this?** To understand why the deployment doesn't store your AWS password in GitHub

---

## The Old Way (Credentials)

**How it worked:**
1. Create AWS access key (like a password)
2. Copy it to GitHub Secrets
3. GitHub Actions uses it to access AWS
4. The key never expires

**Problems:**
- ❌ Your AWS password stored in GitHub
- ❌ If GitHub is compromised, so is your AWS account
- ❌ Key lasts forever (must manually rotate)
- ❌ One key works for ALL projects (compromised key impacts everything)

---

## The New Way (OIDC)

**How it works:**

```
GitHub Actions Pipeline Starts
      ↓
GitHub says: "I am github.com/alice/bluegreen_deployment"
      ↓
AWS verifies the identity (checks the signature)
      ↓
AWS says: "OK, here's a temporary token"
      ↓
Token lasts 1 hour only
      ↓
After 1 hour, token expires automatically
```

**Benefits:**
- ✅ No AWS password in GitHub
- ✅ Even if GitHub is compromised, the token is worthless (expired)
- ✅ Automatic rotation (new token each deployment)
- ✅ Each repository has its own role (compromised repo doesn't affect others)

---

## How This Project Uses OIDC

### Step 1: Terraform Creates an IAM Role

When you run `./deploy.sh`, Terraform creates a role in AWS:

```
IAM Role: github-oidc-role
Trust Policy: "Only github.com/alice/bluegreen_deployment can use this"
Permissions: ECR push, ECS deploy, CodeDeploy, etc.
```

### Step 2: deploy.sh Sets GitHub Secret

```bash
gh secret set AWS_ROLE_ARN --body "arn:aws:iam::123456789012:role/github-oidc-role"
```

This tells GitHub: "Use this role for deployments"

### Step 3: GitHub Actions Assumes the Role

```yaml
- name: Log in to AWS
  uses: aws-actions/configure-aws-credentials@v4
  with:
    role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
    aws-region: us-east-2
```

GitHub:
1. Generates a signed token proving it's this repository
2. Sends the token to AWS
3. AWS verifies the signature
4. AWS returns temporary credentials (valid 1 hour)
5. GitHub uses them to build and deploy
6. After 1 hour, credentials are worthless

### Step 4: Deployment Happens

With temporary credentials, GitHub Actions can:
- Push Docker image to ECR
- Deploy to ECS
- Run CodeDeploy
- Same permissions, temporary access

### Step 5: Automatic Cleanup

- Temporary credentials expire in 1 hour
- Cannot be reused
- Next deployment gets a new token
- Never stored anywhere

---

## Why OIDC is Better

| Aspect | Credentials | OIDC |
|--------|-------------|------|
| **Stored in GitHub?** | Yes (password) | No |
| **Lifetime** | Forever (never expires) | 1 hour (auto-revokes) |
| **Rotation** | Manual (rarely done) | Automatic (every deployment) |
| **If compromised** | Account breached forever | Token already expired |
| **Per-repository** | Same key for all repos | Unique role per repo |
| **Audit trail** | Hard to track | Full CloudTrail logs |

---

## What You Don't Need to Do

You don't need to:
- ❌ Create AWS access keys
- ❌ Copy keys to GitHub
- ❌ Store passwords anywhere
- ❌ Rotate keys manually
- ❌ Manage multiple keys

The script does all of it automatically.

---

## The Trust Relationship

Terraform creates this trust policy:

```json
{
  "Effect": "Allow",
  "Principal": { "Federated": "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com" },
  "Action": "sts:AssumeRoleWithWebIdentity",
  "Condition": {
    "StringLike": {
      "token.actions.githubusercontent.com:sub": "repo:alice/bluegreen_deployment:*"
    }
  }
}
```

**What this means:**
- Principal: GitHub (the OIDC provider)
- Action: Can assume this role
- Condition: **ONLY if the repository is alice/bluegreen_deployment**

So:
- ✅ alice/bluegreen_deployment can deploy
- ✅ charlie/my-app can deploy to their own role
- ❌ bob/evil-repo CANNOT deploy to alice's resources

---

## If You Fork the Project

When you fork alice/bluegreen_deployment to bob/my-bluegreen:

1. Terraform creates a NEW role for bob/my-bluegreen
2. Trust policy says: "Only bob/my-bluegreen can use this"
3. GitHub Actions gets bob's role ARN
4. bob's deployments work
5. alice's deployments are unaffected
6. Neither can access the other's AWS resources

Completely isolated. Secure by default.

---

## Troubleshooting OIDC Issues

### "OIDC role does not trust this repository"

**Problem:** GitHub repo doesn't match what Terraform expects

**Fix:** Check your `terraform/terraform.tfvars`:
```bash
grep github_repo terraform/terraform.tfvars
# Should print: github_repo = "your-actual-username/repo-name"

git remote -v
# Should show your actual GitHub URL
```

If they don't match, update terraform/terraform.tfvars

### "AWS_ROLE_ARN secret not found"

**Problem:** deploy.sh hasn't set it yet

**Fix:** Run `./deploy.sh` again (it sets the secret automatically)

### "AssumeRole failed: User not authorized"

**Problem:** Role exists but GitHub doesn't trust the repository

**Fix:**
1. Delete the role: `terraform destroy`
2. Update terraform/terraform.tfvars with correct github_repo
3. Run `./deploy.sh` again

---

## Why You Should Care

1. **More Secure:** No permanent passwords in GitHub
2. **Automatic Rotation:** New credentials every deployment
3. **Per-Repository:** Each repo only gets its own permissions
4. **Audit-Friendly:** Every action logged in CloudTrail
5. **Industry Standard:** AWS, Google Cloud, Azure all use OIDC

This is how real production systems work.

---

## Related Reading

- [07-configuration.md](07-configuration.md) — How to configure
- [04-aws-setup.md](04-aws-setup.md) — AWS setup
- [08-troubleshooting.md](08-troubleshooting.md) — Fix problems

---

**Key Takeaway:** No passwords, no keys, no credentials in GitHub. Just automatic OIDC tokens that expire in 1 hour. Secure by default.
