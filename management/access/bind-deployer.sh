#!/usr/bin/env bash
# One-time administrator step between core-identities and the full core apply.
set -euo pipefail
[[ $# == 2 && $1 =~ ^[a-z][a-z0-9-]{1,22}[a-z0-9]-mgmt$ && $2 =~ ^(check|apply)$ ]] || exit 2
project=$1
mode=$2
member="serviceAccount:pf-deployer@$project.iam.gserviceaccount.com"
gcloud iam service-accounts describe "${member#serviceAccount:}" --project="$project" --format=json |
  jq -e --arg project "$project" '.projectId==$project and (.disabled|not)' >/dev/null
# Validate all three immutable IDs against the expected root before any grant.
state=$(gcloud storage cat "gs://$project-state/management/core/default.tfstate" |
  jq -ce '[.resources[]|select(.mode=="managed" and .type=="google_service_account" and .module==null)|
    .instances[].attributes|{email,unique_id,project}] | select(length==3)')
names=(pf-management-nodes pf-management-kcc pf-child-installer)
for name in "${names[@]}"; do
  addr="$name@$project.iam.gserviceaccount.com"
  gcloud iam service-accounts describe "$addr" --project="$project" --format=json |
    jq -e --argjson saved "$state" --arg project "$project" --arg addr "$addr" '
      . as $sa | .email==$addr and .projectId==$project and (.disabled|not)
      and (.uniqueId|test("^[0-9]+$")) and
      any($saved[]; .project==$project and .email==$addr and .unique_id==$sa.uniqueId)' >/dev/null
done
missing=0
for name in "${names[@]}"; do
  addr="$name@$project.iam.gserviceaccount.com"
  role=roles/iam.serviceAccountAdmin
  if [[ $name == pf-management-nodes ]]; then role=roles/iam.serviceAccountUser; fi
  has_grant() {
    policy=$(gcloud iam service-accounts get-iam-policy "$addr" --project="$project" --format=json) || exit 1
    printf '%s\n' "$policy" |
      jq -e --arg role "$role" --arg member "$member" '
        any(.bindings[]?; .condition==null and .role==$role and (.members|index($member)!=null))' >/dev/null
  }
  if has_grant; then echo "$name verified"; continue; fi
  if [[ $mode == check ]]; then
    echo "$name missing $role"; missing=1; continue
  fi
  gcloud iam service-accounts add-iam-policy-binding "$addr" --project="$project" \
    --role="$role" --member="$member" --quiet --format=none
  has_grant
done
exit "$missing"
