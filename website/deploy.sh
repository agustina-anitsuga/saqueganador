#!/usr/bin/env bash
# Build the website and publish it to the S3 bucket behind CloudFront
# (`saqueganador` SAM stack, ../template.yaml). Replaces the Amplify Hosting
# build. Bucket and distribution ids come from the stack outputs.
#
#   ./deploy.sh          # build + upload + invalidate
#   ./deploy.sh --dry    # build only
set -euo pipefail
cd "$(dirname "$0")"
export AWS_REGION=us-east-1 AWS_PAGER=""
STACK=saqueganador

npm run build
DIST=dist/apm
[ "${1:-}" = "--dry" ] && { echo "Built $DIST — not deployed (--dry)"; exit 0; }

output() {
  aws cloudformation describe-stacks --stack-name "$STACK" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue" --output text
}
BUCKET=$(output WebsiteBucketName)
DIST_ID=$(output WebsiteDistributionId)

# Hashed bundles: cache for a year. index.html: always revalidate, so a new
# deploy shows up right away.
aws s3 sync "$DIST" "s3://$BUCKET" --delete --exclude index.html \
  --cache-control "public,max-age=31536000,immutable"
aws s3 cp "$DIST/index.html" "s3://$BUCKET/index.html" --cache-control "no-cache"
aws cloudfront create-invalidation --distribution-id "$DIST_ID" --paths "/index.html" "/" \
  --query 'Invalidation.Id' --output text
echo "Deployed to $BUCKET ($DIST_ID)"
