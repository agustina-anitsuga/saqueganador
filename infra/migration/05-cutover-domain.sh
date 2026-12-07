#!/usr/bin/env bash
# Step 5 — move saqueganador.com.ar / www from Amplify Hosting to the new
# CloudFront distribution. A CloudFront alias can only be on one distribution,
# so this causes a few minutes of downtime: remove Amplify's domain
# association, remove the DNS records pointing at Amplify's distribution, then
# `sam deploy` with the custom domain enabled (adds aliases + DNS records).
source "$(dirname "$0")/common.sh"
ROOT="$HERE/../.."

NEW_CF=$(aws cloudformation describe-stacks --stack-name "$SAM_STACK" \
  --query "Stacks[0].Outputs[?OutputKey=='WebsiteCloudFrontDomain'].OutputValue" --output text)
echo "New distribution: https://$NEW_CF — test it before continuing (login, team, ranking)."
confirm "Site works on https://$NEW_CF and you're ready for a few minutes of downtime?"

if aws amplify get-domain-association --app-id "$AMPLIFY_APP_ID" --domain-name "$DOMAIN" >/dev/null 2>&1; then
  aws amplify delete-domain-association --app-id "$AMPLIFY_APP_ID" --domain-name "$DOMAIN" >/dev/null
  echo -n "Waiting for Amplify to release the domain"
  while aws amplify get-domain-association --app-id "$AMPLIFY_APP_ID" --domain-name "$DOMAIN" >/dev/null 2>&1; do
    echo -n "."; sleep 10
  done; echo
fi

# Delete the apex A and www CNAME still pointing at Amplify's distribution
# (CloudFormation can't create a record that already exists).
python3 - "$HOSTED_ZONE_ID" "$AMPLIFY_CF_DOMAIN" "$WORK/dns-delete.json" <<'PY'
import json, subprocess, sys
zone, old_cf, out = sys.argv[1:]
rrs = json.loads(subprocess.check_output(["aws","route53","list-resource-record-sets",
      "--hosted-zone-id",zone,"--output","json"]))["ResourceRecordSets"]
def target(r):
    if "AliasTarget" in r: return r["AliasTarget"]["DNSName"]
    return " ".join(x["Value"] for x in r.get("ResourceRecords", []))
changes=[{"Action":"DELETE","ResourceRecordSet":r} for r in rrs
         if r["Type"] in ("A","AAAA","CNAME") and old_cf in target(r)]
for c in changes: print("  delete", c["ResourceRecordSet"]["Name"], c["ResourceRecordSet"]["Type"])
json.dump({"Changes":changes}, open(out,"w"))
PY
if [ "$(python3 -c "import json;print(len(json.load(open('$WORK/dns-delete.json'))['Changes']))")" != "0" ]; then
  aws route53 change-resource-record-sets --hosted-zone-id "$HOSTED_ZONE_ID" \
    --change-batch "file://$WORK/dns-delete.json" --query 'ChangeInfo.Status' --output text
fi

cd "$ROOT"
sam deploy --parameter-overrides EnableCustomDomain=true
echo "Check https://www.$DOMAIN and https://$DOMAIN (redirect). DNS can take a few minutes."
