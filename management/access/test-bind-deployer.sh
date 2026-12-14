#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export LOG="$tmp/log"
touch "$LOG"
cat > "$tmp/gcloud" <<'MOCK'
#!/usr/bin/env bash
set -eu
p=sample-mgmt
names=(pf-management-nodes pf-management-kcc pf-child-installer)
case "$1 $2 $3" in
  'storage cat gs://sample-mgmt-state/management/core/default.tfstate')
    printf '%s\n' "${names[@]}" | jq -Rn --arg p "$p" '
      {resources:[{mode:"managed",type:"google_service_account",instances:
      [inputs|{attributes:{email:(.+"@"+$p+".iam.gserviceaccount.com"),unique_id:"123",project:$p}}]}]}' ;;
  'iam service-accounts describe')
    id=123
    if [[ ${MISMATCH:-} == yes && $4 == pf-child-installer@* ]]; then id=456; fi
    jq -n --arg addr "$4" --arg id "$id" --arg p "$p" '{email:$addr,projectId:$p,uniqueId:$id}' ;;
  'iam service-accounts get-iam-policy')
    if [[ ${FAIL_READ:-} == yes ]]; then exit 1; fi
    if grep -q "^$4 " "$LOG"; then
      role=$(awk -v n="$4" '$1==n{print $2;exit}' "$LOG")
      jq -n --arg role "$role" '{bindings:[{role:$role,members:["serviceAccount:pf-deployer@sample-mgmt.iam.gserviceaccount.com"]}]}'
    else echo '{}'; fi ;;
  'iam service-accounts add-iam-policy-binding')
    [[ "$7" == --member=serviceAccount:pf-deployer@sample-mgmt.iam.gserviceaccount.com ]]
    echo "$4 ${6#--role=}" >> "$LOG" ;;
  *) exit 2 ;;
esac
MOCK
chmod +x "$tmp/gcloud"
export PATH="$tmp:$PATH"
if bash bind-deployer.sh sample-mgmt check; then exit 1; fi
if MISMATCH=yes bash bind-deployer.sh sample-mgmt apply; then exit 1; fi
if FAIL_READ=yes bash bind-deployer.sh sample-mgmt apply; then exit 1; fi
test ! -s "$LOG"
bash bind-deployer.sh sample-mgmt apply
bash bind-deployer.sh sample-mgmt apply
bash bind-deployer.sh sample-mgmt check
test "$(wc -l < "$LOG")" -eq 3
test "$(grep -c 'roles/iam.serviceAccountAdmin$' "$LOG")" -eq 2
grep -q '^pf-management-nodes@.* roles/iam.serviceAccountUser$' "$LOG"
