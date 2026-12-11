# Prerequisites & Environment Setup

## Required Tools

You need five tools installed on your machine. All are free and open-source.

### 1. Git

Download and install from https://git-scm.com/

**Verify installation:**
```bash
git --version
# Expected: git version 2.x or higher
```

**Configure Git:**
```bash
git config --global user.name "Your Name"
git config --global user.email "your.email@example.com"
```

### 2. GitHub CLI (`gh`)

Download from https://cli.github.com/

**Verify installation:**
```bash
gh --version
# Expected: gh version 2.x or higher
```

**Authenticate with GitHub:**
```bash
gh auth login

# Follow the prompts:
# - What is your preferred protocol for Git operations? → SSH
# - Upload your SSH public key? → Yes
# - Title for your SSH key? → Press Enter (default)
```

### 3. AWS CLI

Download from https://aws.amazon.com/cli/

**Verify installation:**
```bash
aws --version
# Expected: aws-cli/2.x.x
```

**Configure AWS credentials:**
```bash
aws configure --profile bluegreen

# Enter your AWS credentials when prompted:
# AWS Access Key ID: [your access key]
# AWS Secret Access Key: [your secret key]
# Default region name: us-east-2
# Default output format: json
```

### 4. Docker & Docker Desktop

Download Docker Desktop for your OS from https://www.docker.com/products/docker-desktop

**Verify installation:**
```bash
docker --version
# Expected: Docker version 20.x or higher

docker ps
# Expected: (empty list of containers, or existing containers if you have any)
```

**Important:** Docker Desktop must be running. Start it from your Applications folder and verify it's running before attempting deployment.

### 5. Terraform

Download from https://www.terraform.io/downloads.html

**Verify installation:**
```bash
terraform --version
# Expected: Terraform v1.5 or higher
```

### 6. Python 3.12

Download from https://www.python.org/downloads/ (required for running local tests)

**Verify installation:**
```bash
python --version
# Expected: Python 3.12.x

pip --version
# Expected: pip 24.x or higher
```

## GitHub SSH Setup (Dual Account Support)

If you use multiple GitHub accounts, set up SSH aliases so the deployment script can automatically detect which account to use.

### For Single GitHub Account

No special setup needed. The script will use your default SSH key.

### For Multiple GitHub Accounts

Edit `~/.ssh/config` and add entries for each account:

```
# GitHub account 1 - Personal
Host github-personal
    HostName github.com
    User git
    IdentityFile ~/.ssh/id_rsa_personal
    AddKeysToAgent yes

# GitHub account 2 - Work/GenAI
Host github-genai
    HostName github.com
    User git
    IdentityFile ~/.ssh/id_rsa_genai
    AddKeysToAgent yes
```

**Then use the alias in your git remote URL:**
```bash
git remote add origin git@github-genai:your-username/bluegreen_test.git
```

The deploy script will automatically detect and use the correct SSH alias.

## Verify All Prerequisites

Run this command to check everything is installed and accessible:

```bash
bash << 'EOF'
echo "✅ Checking prerequisites..."
for tool in git gh docker aws terraform python; do
    if command -v $tool &> /dev/null; then
        echo "✓ $tool is installed"
    else
        echo "✗ $tool is NOT installed"
    fi
done

echo ""
echo "Docker status:"
if docker ps > /dev/null 2>&1; then
    echo "✓ Docker is running"
else
    echo "✗ Docker is NOT running (or permission denied)"
fi

echo ""
echo "AWS credentials:"
if aws sts get-caller-identity --profile bluegreen > /dev/null 2>&1; then
    echo "✓ AWS profile 'bluegreen' is configured and working"
else
    echo "✗ AWS profile 'bluegreen' is not configured or invalid"
fi

echo ""
echo "GitHub authentication:"
if gh auth status > /dev/null 2>&1; then
    echo "✓ GitHub CLI is authenticated"
else
    echo "✗ GitHub CLI is not authenticated (run 'gh auth login')"
fi
EOF
```

## AWS Account Requirements

You need:
- An AWS account with billing enabled
- An IAM user with programmatic access (Access Key ID + Secret Access Key)
- Permissions to create: VPC, ECS, ECR, ALB, CodeDeploy, CloudWatch, IAM roles

**Estimated cost:** $32-41/month when running (or $0 when destroyed)

## SSH Key Requirements

The deployment script uses SSH to authenticate with GitHub. It does NOT modify your SSH keys or config.

**Verify your SSH keys:**
```bash
# List all SSH keys
ssh-add -l

# If empty, add your keys
ssh-add ~/.ssh/id_rsa
# Or your named key:
ssh-add ~/.ssh/id_rsa_genai
```

**Test SSH connection to GitHub:**
```bash
# For single account:
ssh -T git@github.com

# For dual accounts:
ssh -T git@github-personal
ssh -T git@github-genai

# Expected output: "Hi [username]! You've successfully authenticated..."
```

## GitHub Repository Requirements

You need a GitHub repository. It can be:
- **Public** (recommended for learning)
- **Private** (requires additional setup for OIDC)

The deploy script will push code to this repository and trigger GitHub Actions.

## Next Steps

Once all prerequisites are installed:

1. ✅ All tools installed
2. ✅ AWS profile configured
3. ✅ GitHub CLI authenticated
4. ✅ GitHub repository created

Proceed to [02-quick-start.md](02-quick-start.md) for deployment instructions.
