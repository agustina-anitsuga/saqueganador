#!/usr/bin/env bash
# Step 2 — delete the Amplify Gen 1 backend stack. The user pool and web client
# survive (step 1). Also removed with it: the unused native app client
# (pnpqm21jji5r7uvra5rmtouvk), Amplify's auth/unauth IAM roles and its
# client-config Lambda. The deployment bucket is Retain and is removed in step 6.
source "$(dirname "$0")/common.sh"

AUTH_STACK=$(aws cloudformation describe-stack-resource --stack-name "$AMPLIFY_ROOT_STACK" \
  --logical-resource-id "$AMPLIFY_AUTH_LOGICAL_ID" --query 'StackResourceDetail.PhysicalResourceId' --output text)
aws cloudformation get-template --stack-name "$AUTH_STACK" --output json | python3 -c '
import json,sys
b=json.load(sys.stdin)["TemplateBody"]; b=json.loads(b) if isinstance(b,str) else b
ok=all(b["Resources"][r].get("DeletionPolicy")=="Retain" for r in ("UserPool","UserPoolClientWeb"))
sys.exit(0 if ok else "Step 1 not applied — refusing to delete (it would delete the user pool).")'
echo "OK: user pool and web client are marked Retain."
echo "Users in pool: $(aws cognito-idp describe-user-pool --user-pool-id $USER_POOL_ID --query UserPool.EstimatedNumberOfUsers)"

if aws amplify get-backend-environment --app-id "$AMPLIFY_APP_ID" --environment-name main >/dev/null 2>&1; then
  confirm "Detach backend env 'main' from the Amplify app?"
  aws amplify delete-backend-environment --app-id "$AMPLIFY_APP_ID" --environment-name main >/dev/null
fi

confirm "DELETE CloudFormation stack $AMPLIFY_ROOT_STACK (pool is retained)?"
aws cloudformation delete-stack --stack-name "$AMPLIFY_ROOT_STACK"
echo "Waiting for delete..."
aws cloudformation wait stack-delete-complete --stack-name "$AMPLIFY_ROOT_STACK"

aws cognito-idp describe-user-pool --user-pool-id "$USER_POOL_ID" \
  --query 'UserPool.{pool:Id,users:EstimatedNumberOfUsers}' --output table
aws cognito-idp describe-user-pool-client --user-pool-id "$USER_POOL_ID" --client-id "$USER_POOL_CLIENT_ID" \
  --query 'UserPoolClient.ClientId' --output text
echo "Done — pool and web client still exist."
