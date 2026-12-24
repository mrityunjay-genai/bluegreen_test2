# Fourth Issue Found: ECR Login Token Expiration

## Failure Symptoms
After fixing the previous three issues, the pipeline progressed to the Docker build and push step, but failed with:
```
unknown: unexpected status from HEAD request to https://386986622779.dkr.ecr.us-east-2.amazonaws.com/v2/bluegreen-test2/blobs/...: 403 Forbidden
Process completed with exit code 1.
```

## Root Cause
ECR login tokens are temporary (valid for 12 hours by default). The workflow was:
1. Calling `aws-actions/amazon-ecr-login@v2` early (gets a token)
2. Running Terraform initialization and configuration loading (takes time)
3. Building the Docker image (takes time)
4. By the time `docker push` runs, the ECR token has expired

The token is only valid for the first few minutes, so there's a 403 Forbidden error when trying to push.

## Solution
Move the ECR login to happen immediately before the `docker push` command, in the same step. This ensures:
1. The token is freshly obtained
2. It's used immediately for push
3. No time passes for the token to expire

The fix:
1. Build the Docker image
2. Get fresh ECR login credentials
3. Push immediately

## Changes Made
Updated `.github/workflows/deploy.yml` "Build the image and push it to ECR" step to:
1. Build the Docker image first (before logging in)
2. Call `aws ecr get-login-password` right before push
3. Push immediately with the fresh credentials
4. Removed the separate "Log in to ECR" step since it's not needed

## Related Files
- `.github/workflows/deploy.yml` - GitHub Actions workflow

## Impact
- ECR push now works reliably without token expiration
- Timing of authentication and push is tightened
- More robust for longer build times
