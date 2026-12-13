#!/usr/bin/env bash
# A separate management registry grant for an approved environment GKE node identity.
set -euo pipefail
project=${TF_VAR_project_id:?}
apply=${APPLY:-false}
[[ "$project" =~ ^[a-z][a-z0-9-]{1,13}[a-z0-9]-mgmt$ && "$apply" =~ ^(true|false)$ ]] || exit 2
case "${COMPONENT:-dev-pull}" in
  dev-pull) target=dev ;;
  staging-pull) target=staging ;;
  *) exit 2 ;;
esac
host="${project%-mgmt}-$target-platform"
[[ ${#host} -le 30 ]] || exit 2
account="gke-$target-nodes"
node="$account@$host.iam.gserviceaccount.com"
endpoint=$(gcloud container clusters describe pf-management --zone=us-central1-a --project="$project" \
  --format='value(controlPlaneEndpointsConfig.dnsEndpointConfig.endpoint)')
[[ "$endpoint" =~ ^[a-z0-9.-]+\.gke\.goog$ ]] || exit 1
# Never take a caller-supplied IAM member or send credentials to a manifest URL.
url="https://$endpoint/apis/iam.cnrm.cloud.google.com/v1beta1/namespaces/environments/iamserviceaccounts/$account"
printf 'Authorization: Bearer %s\n' "${ACCESS_TOKEN:?}" |
  curl --max-time 30 -fsS -H @- "$url" |
  jq -e --arg account "$account" --arg node "$node" --arg host "$host" '
    .kind == "IAMServiceAccount" and .metadata.name == $account
    and .metadata.deletionTimestamp == null
    and .metadata.annotations["cnrm.cloud.google.com/project-id"] == $host
    and .metadata.labels["app.kubernetes.io/managed-by"] == "platform-management"
    and .status.email == $node and .status.observedGeneration == .metadata.generation
    and any(.status.conditions[]; .type=="Ready" and .status=="True")' >/dev/null || {
      echo 'The node identity is not ready or does not match the selected environment.' >&2
      exit 1
    }
unset ACCESS_TOKEN
echo "Verified the $target node identity on management."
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
  echo 'Verified the selected workload nodes can read the management workloads repository.'
else
  echo 'Proposed change: grant the selected workload nodes reader on the workloads repository.'
fi
