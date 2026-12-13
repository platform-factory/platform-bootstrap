#!/usr/bin/env bash
# Run the real script with inert gcloud and curl replacements in this process.
set -euo pipefail
cd "$(dirname "$0")"
export TF_VAR_project_id=sample-mgmt ACCESS_TOKEN=mock
for fixture in dev staging; do
  fixture_account="gke-$fixture-nodes"
  platform="sample-$fixture-platform"
  email="$fixture_account@$platform.iam.gserviceaccount.com"
  fixture_path=$(mktemp)
  trap 'rm -- "$fixture_path"' EXIT
  echo '{}' > "$fixture_path"
  gcloud() {
    case "$*" in
      'container clusters describe '*) echo test.gke.goog ;;
      'artifacts repositories get-iam-policy '*) cat "$fixture_path" ;;
      'artifacts repositories add-iam-policy-binding '*)
        [[ "$*" == *"--member=serviceAccount:$email"* && "$*" == *"--role=roles/artifactregistry.reader"* ]]
        jq -n --arg member "serviceAccount:$email" '{bindings:[{role:"roles/artifactregistry.reader",members:[$member]}]}' > "$fixture_path" ;;
      *) return 2 ;;
    esac
  }
  curl() {
    read -r line
    [[ "$line" == "Authorization: Bearer mock" ]]
    jq -n --arg name "$fixture_account" --arg host "$platform" --arg email "$email" '{
      kind:"IAMServiceAccount", metadata:{name:$name,generation:1,
      annotations:{"cnrm.cloud.google.com/project-id":$host},
      labels:{"app.kubernetes.io/managed-by":"platform-management"}},
      status:{email:$email,observedGeneration:1,conditions:[{type:"Ready",status:"True"}]}}'
  }
  # Each check runs in a subshell so variable changes cannot affect other cases.
  for target in dev staging prod; do
    if [[ "$target" == "$fixture" ]]; then continue; fi
    if (COMPONENT=$target-pull APPLY=true source ./dev-pull.sh); then exit 1; fi
    test "$(cat "$fixture_path")" = '{}'
  done
  (COMPONENT=$fixture-pull APPLY=false source ./dev-pull.sh)
  test "$(cat "$fixture_path")" = '{}'
  (COMPONENT=$fixture-pull APPLY=true source ./dev-pull.sh)
  (COMPONENT=$fixture-pull APPLY=true source ./dev-pull.sh) | grep 'already configured'
  rm -- "$fixture_path"
  trap - EXIT
done
