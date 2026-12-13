#!/usr/bin/env bash
# A separate management registry grant for the development GKE node identity.
set -euo pipefail
project=${TF_VAR_project_id:?}
apply=${APPLY:-false}
[[ "$project" =~ ^[a-z][a-z0-9-]{1,13}[a-z0-9]-mgmt$ && "$apply" =~ ^(true|false)$ ]] || exit 2
host="${project%-mgmt}-dev-platform"
node="gke-dev-nodes@$host.iam.gserviceaccount.com"
endpoint=$(gcloud container clusters describe pf-management --zone=us-central1-a --project="$project" \
  --format='value(controlPlaneEndpointsConfig.dnsEndpointConfig.endpoint)')
[[ "$endpoint" =~ ^[a-z0-9.-]+\.gke\.goog$ ]] || exit 1
# Never take a caller-supplied IAM member or send credentials to a manifest URL.
url="https://$endpoint/apis/iam.cnrm.cloud.google.com/v1beta1/namespaces/environments/iamserviceaccounts/gke-dev-nodes"
printf 'Authorization: Bearer %s\n' "${ACCESS_TOKEN:?}" |
  curl --max-time 30 -fsS -H @- "$url" |
  jq -e --arg node "$node" --arg host "$host" '
    .kind == "IAMServiceAccount" and .metadata.name == "gke-dev-nodes"
    and .metadata.deletionTimestamp == null
    and .metadata.annotations["cnrm.cloud.google.com/project-id"] == $host
    and .metadata.labels["app.kubernetes.io/managed-by"] == "platform-management"
    and .status.email == $node and .status.observedGeneration == .metadata.generation
    and any(.status.conditions[]; .type=="Ready" and .status=="True")' >/dev/null
unset ACCESS_TOKEN
echo 'Verified the development node identity on management.'
repo=(workloads --location=us-central1 --project="$project")
has_grant() {
  jq -e --arg member "serviceAccount:$node" '
    any(.bindings[]?; .role == "roles/artifactregistry.reader" and .condition == null
        and (.members | index($member)) != null)' >/dev/null
}
policy=$(gcloud artifacts repositories get-iam-policy "${repo[@]}" --format=json)
if has_grant <<<"$policy"; then
  echo 'Repository reader already configured.'
elif [[ "$apply" == true ]]; then
  gcloud artifacts repositories add-iam-policy-binding "${repo[@]}" \
    --role=roles/artifactregistry.reader --member="serviceAccount:$node" --format=none --quiet
  gcloud artifacts repositories get-iam-policy "${repo[@]}" --format=json | has_grant
  echo 'Verified the development nodes can read the management workloads repository.'
else
  echo 'Proposed change: grant the development nodes reader on the workloads repository.'
fi
