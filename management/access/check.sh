#!/usr/bin/env bash
# Compare the deployed trust with the reviewed GitHub repository and workflow.
set -euo pipefail
fail() { echo "Access check failed ($1)" >&2; exit 1; }
usage() { fail 'use bootstrap PROJECT OWNER_ID REPO_ID or publish PROJECT OWNER_ID REPO_ID WORKFLOW_SHA'; }

provider=${1:-}
project=${2:-}
owner=${3:-}
repo=${4:-}
org=${TF_VAR_github_owner:-}
export LC_ALL=C
[[ $org =~ ^[a-z]([a-z0-9-]{0,37}[a-z0-9])?$ &&
   $org != *--* && $org != platform-factory ]] ||
  fail 'set TF_VAR_github_owner to a lowercase adopter organization beginning with a letter'
[[ $project =~ ^[a-z][a-z0-9-]{4,28}[a-z0-9]$ ]] || usage
[[ $owner =~ ^[0-9]+$ && $repo =~ ^[0-9]+$ ]] || usage
case $provider in
  bootstrap)
    [[ $# == 4 ]] || usage
    pool=pf-github
    account=pf-deployer
    event=workflow_dispatch
    claim=workflow_ref
    workflow=$org/platform-bootstrap/.github/workflows/management.yml@refs/heads/main
    ;;
  publish)
    [[ $# == 5 && ${5:-} =~ ^[0-9a-f]{40}$ ]] || usage
    pool=pf-images
    account=pf-image-publisher
    event=push
    claim=job_workflow_ref
    workflow=$org/platform-workflows/.github/workflows/publish-hello-world.yml@$5
    ;;
  *) usage ;;
esac

# Keep the current operator's CLI configuration. Never approve interactive changes.
inspect() { gcloud "$@" --project="$project" --format=json </dev/null; }
number=$(inspect projects describe "$project" | jq -er '.projectNumber | tostring | select(test("^[0-9]+$"))') || fail 'project lookup'
base="projects/$number/locations/global/workloadIdentityPools/$pool"
sa="$account@$project.iam.gserviceaccount.com"

inspect iam workload-identity-pools describe "$pool" --location=global |
  jq -e '.state == "ACTIVE" and (.disabled | not)' >/dev/null || fail 'inactive pool'

# A principal set covers every provider in its pool. Require one trusted provider.
expected="assertion.repository_owner_id=='$owner'&&assertion.repository_id=='$repo'"
expected+="&&assertion.ref=='refs/heads/main'&&assertion.event_name=='$event'"
expected+="&&assertion.$claim=='$workflow'"
inspect iam workload-identity-pools providers list --workload-identity-pool="$pool" --location=global |
  jq -e --arg name "$base/providers/$provider" --arg expected "$expected" '
    length == 1 and (.[0] |
      .name == $name and .state == "ACTIVE" and (.disabled | not) and
      .oidc.issuerUri == "https://token.actions.githubusercontent.com" and
      .attributeMapping["attribute.repository_id"] == "assertion.repository_id" and
      (.attributeCondition | gsub(" *&& *"; "&&") | gsub(" *== *"; "==")) == $expected
    )' >/dev/null || fail 'provider, issuer, mapping or exact branch and workflow policy'

inspect iam service-accounts describe "$sa" |
  jq -e --arg sa "$sa" '.email == $sa and (.disabled | not)' >/dev/null || fail 'inactive service account'
inspect iam service-accounts keys list --iam-account="$sa" --managed-by=user |
  jq -e '. == []' >/dev/null || fail 'user-managed service account keys'
inspect iam service-accounts get-iam-policy "$sa" |
  jq -e --arg member "principalSet://iam.googleapis.com/$base/attribute.repository_id/$repo" '
    [.bindings[] | select(.role == "roles/iam.workloadIdentityUser")] |
    length == 1 and .[0].members == [$member] and .[0].condition == null
  ' >/dev/null || fail 'service account workload identity binding'
echo "$account federation settings match the expected repository and workflow."
