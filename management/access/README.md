# Check keyless access

The deployment and publishing jobs each exchange a GitHub OpenID Connect token through a dedicated
[Workload Identity Federation provider](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines).
No laptop session or service account key is required for CI.

| Service account | Pool and provider | Trusted event on `main` | Authority |
| --- | --- | --- | --- |
| `pf-deployer` | `pf-github/bootstrap` | Manual dispatch of [management.yml](../../.github/workflows/management.yml) in `platform-bootstrap` | Management Terraform, state and cluster administration |
| `pf-image-publisher` | `pf-images/publish` | Push in `hello-world` through the pinned [reusable workflow](https://github.com/platform-factory/platform-workflows) | Writer on the `workloads` Artifact Registry repository, including all images there |

Protect the two caller branches and workflow changes. Keep billing, downstream
project creation and IAM federation administration separate. Give the publisher
no state or cluster privileges.

## Who pulls the image

Publication and download use different identities. The publisher writes to the shared `workloads` repository. [Node access](dev-pull.sh) handles reads for the selected development or staging node identity. Verify the target environment before granting access. The application service account has a separate purpose. Its domain data permissions do not come from the node’s registry role.

## Inspect without changing access

Run from the repository root with Bash, jq and an authenticated gcloud CLI with
read access to project metadata, the pools, providers, service accounts, key
metadata and their IAM policies. Set the two project variables from the caller
settings and `WORKFLOW_SHA` from the reviewed 40-character `uses:` pin in
your copy of Hello World. Use the same GitHub organization as the [management
source](../README.md#select-the-management-source). Keep identifiers and diagnostic output local.
The publish check here covers the legacy Hello World workflow only. For the
managed build migration use the [registry handoff](../../artifacts/README.md).

```sh
: "${TF_VAR_github_owner:?supply the reviewed GitHub organization}"
export TF_VAR_github_owner
OWNER_ID=$(gh api "orgs/$TF_VAR_github_owner" --jq .id)
BOOTSTRAP_ID=$(gh api "repos/$TF_VAR_github_owner/platform-bootstrap" --jq .id)
HELLO_ID=$(gh api "repos/$TF_VAR_github_owner/hello-world" --jq .id)
bash management/access/check.sh bootstrap "$GCP_PROJECT" "$OWNER_ID" "$BOOTSTRAP_ID"
bash management/access/check.sh publish "$GCP_IMAGE_PROJECT" "$OWNER_ID" "$HELLO_ID" "$WORKFLOW_SHA"
```

The check reads both the provider condition and the service account binding.
It expects one provider per pool, the exact reviewed claim order, an active
identity and zero user-managed keys. Changed conditions require review, even
when equivalent. It cannot prove a token exchange or rule out broader grants
through other roles, groups, projects or folders. Inspect resource grants separately.

```sh
gcloud storage buckets get-iam-policy "gs://$GCP_PROJECT-state"
gcloud artifacts repositories get-iam-policy workloads --location=us-central1 --project="$GCP_IMAGE_PROJECT"
```

## Exercise the GitHub path

The management identity check obtains a temporary credential and verifies that
it can list state objects without running Terraform. Inspect its summary on GitHub.

```sh
# From the installation readiness guide checkout, after staging the local bundle
./pf plan --component identity
./pf install --live --component identity --approve "$REVIEWED_DIGEST"
gh run list -R "$TF_VAR_github_owner/platform-bootstrap" --workflow management.yml --branch main --limit 5
```

For publishing, merge a reviewed application change or [rerun](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs)
a trusted main push that uses the currently authorised workflow SHA. A successful
run publishes a new tag. Check the digest and scan evidence. Pull requests
cannot publish. When upgrading the reusable workflow, coordinate its pin with
the provider's `job_workflow_ref` condition.

```sh
gh run list -R "$TF_VAR_github_owner/hello-world" --branch main --event push --limit 5
gh run rerun "$PUBLISH_RUN_ID" -R "$TF_VAR_github_owner/hello-world"
```

## Local recovery and revocation

For an approved operator with a valid gcloud login and
[impersonation rights](https://docs.cloud.google.com/docs/authentication/use-service-account-impersonation)
on the deployer, restrict impersonation to one command.

```sh
gcloud storage ls "gs://$GCP_PROJECT-state" --impersonate-service-account="pf-deployer@$GCP_PROJECT.iam.gserviceaccount.com" >/dev/null
```

This uses the local CLI identity. Local Terraform typically uses separate
[Application Default Credentials](https://docs.cloud.google.com/docs/authentication/provide-credentials-adc)
(ADC). Both can expire independently. A local test bypasses GitHub's trust
conditions. Never copy ADC, a service account key or a bearer token into CI.

**Revocation changes access.** An identity administrator can stop new exchanges
by [disabling the affected provider](https://docs.cloud.google.com/sdk/gcloud/reference/iam/workload-identity-pools/providers/update-oidc).
Set `PROJECT`, `POOL`, `PROVIDER` and `ACCOUNT` for just one row above.
Inspect the account policy and copy the exact repository principal set into
`MEMBER` before permanently removing its unconditional binding.

```sh
SA="$ACCOUNT@$PROJECT.iam.gserviceaccount.com"
gcloud iam workload-identity-pools providers update-oidc "$PROVIDER" --workload-identity-pool="$POOL" --location=global --project="$PROJECT" --disabled
gcloud iam service-accounts get-iam-policy "$SA" --project="$PROJECT"
gcloud iam service-accounts remove-iam-policy-binding "$SA" --member="$MEMBER" --role=roles/iam.workloadIdentityUser --condition=None --project="$PROJECT"
```

Cancel active runs and review audit logs. Issued tokens can remain usable until
expiry. Local `gcloud auth revoke` and `gcloud auth application-default revoke`
affect local credentials independently and leave GitHub federation configured.

## Workload cluster image access

For the pilot, the management project ends in `-mgmt` and hosts the `workloads` registry. Once Config Connector reports the target node identity ready, the [management workflow](../../.github/workflows/management.yml) can verify it and grant the node reader access to this repository. This separate step is required because the application image and cluster live in different projects. It requires no downstream Terraform stack. All nodes with that identity can read every image in the repository. Keep sensitive images in separate repositories.

Run a preview, review the result, then run the same dispatch with `apply=true` to grant access. The check derives the node identity from the management project and verifies the actual controller record through the management cluster DNS endpoint. Repeated runs leave the same binding in place. Remove the grant separately when retiring an environment. For staging use `component=staging-pull`. The workflow derives a distinct staging account and refuses a development identity in that path.

```sh
# From the installation readiness guide checkout with a staged bundle
./pf plan --component dev-pull
./pf install --live --component dev-pull --approve "$REVIEWED_DIGEST"
```
