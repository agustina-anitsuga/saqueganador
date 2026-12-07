#!/usr/bin/env bash
# Step 0 — stop Amplify Hosting from building on every push to main.
#
# Must run BEFORE pushing the migration commit: the Amplify build runs
# `amplifyPush --simple`, and once the backend stack is gone that could try to
# create a brand-new (empty) user pool and point the website at it. The site
# that's already deployed keeps being served; only new builds stop.
source "$(dirname "$0")/common.sh"

aws amplify get-branch --app-id "$AMPLIFY_APP_ID" --branch-name main \
  --query 'branch.{autoBuild:enableAutoBuild,lastDeploy:updateTime}' --output table
confirm "Disable auto-build on Amplify branch 'main'?"
aws amplify update-branch --app-id "$AMPLIFY_APP_ID" --branch-name main --no-enable-auto-build \
  --query 'branch.enableAutoBuild' --output text
echo "Done."
