# Shared settings for the one-time Amplify -> SAM migration scripts.
set -euo pipefail
export AWS_REGION=us-east-1
export AWS_PAGER=""

ACCOUNT_ID=687400810619
AMPLIFY_APP_ID=dfskv3017xp77          # saqueganador-website (Amplify Hosting)
AMPLIFY_ROOT_STACK=amplify-saqueganador-main-00336
AMPLIFY_AUTH_LOGICAL_ID=authsaqueganadorb39e68f3b39e68f3
AMPLIFY_DEPLOYMENT_BUCKET=amplify-saqueganador-main-00336-deployment
AMPLIFY_CF_DOMAIN=d2bl8oow5ylx4h.cloudfront.net
USER_POOL_ID=us-east-1_1zv8qzlMB
USER_POOL_CLIENT_ID=g8cdtkkv398vqfq69lpsctssb
DOMAIN=saqueganador.com.ar
HOSTED_ZONE_ID=Z06815942KTL7VEDS8B0E
SAM_STACK=saqueganador

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="${TMPDIR:-/tmp}/sg-migration"
mkdir -p "$WORK"

[ "$(aws sts get-caller-identity --query Account --output text)" = "$ACCOUNT_ID" ] \
  || { echo "Wrong AWS account — expected $ACCOUNT_ID"; exit 1; }

confirm() {
  read -r -p "$1 [y/N] " ans
  [ "$ans" = "y" ] || [ "$ans" = "Y" ] || { echo "Aborted."; exit 1; }
}
