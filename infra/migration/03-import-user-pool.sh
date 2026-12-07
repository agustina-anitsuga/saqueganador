#!/usr/bin/env bash
# Step 3 — create the `saqueganador` stack by IMPORTING the existing user pool
# and web client (import-template.yaml). From here on they're managed by
# `sam deploy` with template.yaml at the repo root.
source "$(dirname "$0")/common.sh"

cat > "$WORK/resources-to-import.json" <<JSON
[
  {"ResourceType":"AWS::Cognito::UserPool","LogicalResourceId":"UserPool",
   "ResourceIdentifier":{"UserPoolId":"$USER_POOL_ID"}},
  {"ResourceType":"AWS::Cognito::UserPoolClient","LogicalResourceId":"UserPoolClientWeb",
   "ResourceIdentifier":{"UserPoolId":"$USER_POOL_ID","ClientId":"$USER_POOL_CLIENT_ID"}}
]
JSON

confirm "Create import change set for stack $SAM_STACK?"
aws cloudformation create-change-set --stack-name "$SAM_STACK" --change-set-name import-user-pool \
  --change-set-type IMPORT --template-body "file://$HERE/import-template.yaml" \
  --resources-to-import "file://$WORK/resources-to-import.json" >/dev/null
# (No --tags: an IMPORT can't add tags. The first `sam deploy` adds them from samconfig.toml.)
aws cloudformation wait change-set-create-complete --stack-name "$SAM_STACK" --change-set-name import-user-pool
aws cloudformation describe-change-set --stack-name "$SAM_STACK" --change-set-name import-user-pool \
  --query 'Changes[].ResourceChange.[Action,LogicalResourceId,PhysicalResourceId]' --output table

confirm "Execute the import?"
aws cloudformation execute-change-set --stack-name "$SAM_STACK" --change-set-name import-user-pool
aws cloudformation wait stack-import-complete --stack-name "$SAM_STACK"
echo "Imported. Next: step 4 in documentation/AMPLIFY_TO_SAM_MIGRATION.md (sam deploy)."
