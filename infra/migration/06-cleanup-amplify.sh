#!/usr/bin/env bash
# Step 6 — remove what's left of Amplify once the site is served by the SAM
# stack: the Amplify Hosting app, Amplify's deployment bucket, the stale
# 'develop' environment from 2023 (root stack + nested stacks; its user pool
# no longer existed), Amplify's old ACM validation record, and the
# amplifyapp.com origin in the Function URLs' CORS.
#
# Amplify's custom-resource Lambdas had been moved to nodejs22.x, where their
# `require('aws-sdk')` crashes, so CloudFormation waits 1 hour for an answer
# and then fails the delete (this happened in step 2). Before deleting a stack
# that has them, swap their code for stub-cfn-success.js, which just answers
# SUCCESS — the functions are being deleted anyway.
source "$(dirname "$0")/common.sh"
DEVELOP_STACK=amplify-saqueganador-develop-12116

stub() {
  rm -rf "$WORK/stub" && mkdir -p "$WORK/stub" && cp "$HERE/stub-cfn-success.js" "$WORK/stub/index.js"
  (cd "$WORK/stub" && rm -f ../stub.zip && zip -q ../stub.zip index.js)
  aws lambda update-function-code --function-name "$1" --zip-file "fileb://$WORK/stub.zip" --query FunctionName --output text
  aws lambda wait function-updated --function-name "$1"
}

if aws amplify get-app --app-id "$AMPLIFY_APP_ID" >/dev/null 2>&1; then
  confirm "Delete Amplify Hosting app $AMPLIFY_APP_ID (saqueganador-website)?"
  aws amplify delete-app --app-id "$AMPLIFY_APP_ID" >/dev/null
fi

if aws s3api head-bucket --bucket "$AMPLIFY_DEPLOYMENT_BUCKET" 2>/dev/null; then
  confirm "Empty and delete bucket $AMPLIFY_DEPLOYMENT_BUCKET?"
  aws s3 rm "s3://$AMPLIFY_DEPLOYMENT_BUCKET" --recursive
  aws s3api delete-bucket --bucket "$AMPLIFY_DEPLOYMENT_BUCKET"
fi

if aws cloudformation describe-stacks --stack-name "$DEVELOP_STACK" >/dev/null 2>&1; then
  confirm "Stub the custom-resource Lambdas and delete stale stack $DEVELOP_STACK (and its nested stacks)?"
  for f in amplify-saqueganador-develo-HostedUICustomResource-5x6YpfY6r2zj \
           amplify-saqueganador-deve-HostedUIProvidersCustomR-735PUJ9QuWgW \
           amplify-saqueganador-develop-authTriggerFn7FCFA449-7IGUvDf7Xle0; do
    stub "$f" || true
  done
  aws cloudformation delete-stack --stack-name "$DEVELOP_STACK"
  aws cloudformation wait stack-delete-complete --stack-name "$DEVELOP_STACK"
fi

echo "Remaining manual bits (done on 2026-12-07): delete the _2b3d07ec… ACM validation"
echo "CNAME of Amplify's old certificate, and drop https://main.$AMPLIFY_APP_ID.amplifyapp.com"
echo "from the CORS AllowOrigins of every saqueganador-* Function URL."
