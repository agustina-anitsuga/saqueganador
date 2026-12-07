#!/usr/bin/env bash
# Step 1 — add DeletionPolicy: Retain to the user pool and web client in the
# Amplify CloudFormation stack, so deleting that stack (step 2) leaves them
# alive with all users and passwords.
#
# Done through the ROOT stack (supported path for nested stacks): upload a
# patched copy of the auth nested template to the Amplify deployment bucket,
# then update the root stack with its TemplateURL pointing at it. Nothing
# else changes; CloudFormation reports it as a metadata-only update.
source "$(dirname "$0")/common.sh"

aws cloudformation get-template --stack-name "$AMPLIFY_ROOT_STACK" --output json > "$WORK/root.raw.json"
AUTH_STACK=$(aws cloudformation describe-stack-resource --stack-name "$AMPLIFY_ROOT_STACK" \
  --logical-resource-id "$AMPLIFY_AUTH_LOGICAL_ID" --query 'StackResourceDetail.PhysicalResourceId' --output text)
aws cloudformation get-template --stack-name "$AUTH_STACK" --output json > "$WORK/auth.raw.json"

python3 - "$WORK" "$AMPLIFY_AUTH_LOGICAL_ID" "$AMPLIFY_DEPLOYMENT_BUCKET" <<'PY'
import json, sys
work, auth_id, bucket = sys.argv[1:]
def body(p):
    b = json.load(open(p))["TemplateBody"]
    return json.loads(b) if isinstance(b, str) else b
auth = body(f"{work}/auth.raw.json")
for r in ("UserPool", "UserPoolClientWeb"):
    auth["Resources"][r]["DeletionPolicy"] = "Retain"
    auth["Resources"][r]["UpdateReplacePolicy"] = "Retain"
json.dump(auth, open(f"{work}/auth.patched.json", "w"))
root = body(f"{work}/root.raw.json")
root["Resources"][auth_id]["Properties"]["TemplateURL"] = (
    f"https://s3.amazonaws.com/{bucket}/amplify-cfn-templates/auth/retain-before-sam-migration.json")
json.dump(root, open(f"{work}/root.patched.json", "w"))
print("Patched: UserPool, UserPoolClientWeb -> DeletionPolicy Retain")
PY

PARAMS=$(aws cloudformation describe-stacks --stack-name "$AMPLIFY_ROOT_STACK" \
  --query 'Stacks[0].Parameters[].ParameterKey' --output text | tr '\t' '\n' \
  | sed 's/.*/ParameterKey=&,UsePreviousValue=true/' | tr '\n' ' ')

confirm "Upload patched template and update stack $AMPLIFY_ROOT_STACK?"
aws s3 cp "$WORK/auth.patched.json" \
  "s3://$AMPLIFY_DEPLOYMENT_BUCKET/amplify-cfn-templates/auth/retain-before-sam-migration.json"
aws s3 cp "$WORK/root.patched.json" "s3://$AMPLIFY_DEPLOYMENT_BUCKET/root-retain-before-sam-migration.json"
# shellcheck disable=SC2086
aws cloudformation update-stack --stack-name "$AMPLIFY_ROOT_STACK" \
  --template-url "https://s3.amazonaws.com/$AMPLIFY_DEPLOYMENT_BUCKET/root-retain-before-sam-migration.json" \
  --parameters $PARAMS --capabilities CAPABILITY_IAM CAPABILITY_NAMED_IAM CAPABILITY_AUTO_EXPAND
echo "Waiting for update..."
aws cloudformation wait stack-update-complete --stack-name "$AMPLIFY_ROOT_STACK"

echo "Verifying the live nested template:"
aws cloudformation get-template --stack-name "$AUTH_STACK" --output json | python3 -c '
import json,sys
b=json.load(sys.stdin)["TemplateBody"]; b=json.loads(b) if isinstance(b,str) else b
ok=all(b["Resources"][r].get("DeletionPolicy")=="Retain" for r in ("UserPool","UserPoolClientWeb"))
print("UserPool + UserPoolClientWeb retained:", ok); sys.exit(0 if ok else 1)'
