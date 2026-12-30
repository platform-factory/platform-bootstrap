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

Publication and download use different identities. The publisher writes to the shared `workloads` repository. [platform-access](https://github.com/platform-factory/platform-access) lists who may do each, and the management cluster applies it as its own identity, `pf-platform-access`. An administrator starts each sync by hand. A cluster's machines can download every image in that repository, so keep sensitive images in a separate one. The application service account has a separate purpose. Its domain data permissions do not come from the node’s registry role.

## Inspect without changing access

Run from the repository root with Bash, jq and an authenticated gcloud CLI with
read access to project metadata, the pools, providers, service accounts, key
metadata and their IAM policies. Set the two project variables from the caller
settings. Use the same GitHub organization as the [management
source](../README.md#select-the-management-source). Keep identifiers and diagnostic output local.
To check publishing, run the [comparison](https://github.com/platform-factory/platform-access#what-the-comparison-reads) in platform-access instead.

```sh
: "${TF_VAR_github_owner:?supply the reviewed GitHub organization}"
export TF_VAR_github_owner
OWNER_ID=$(gh api "orgs/$TF_VAR_github_owner" --jq .id)
BOOTSTRAP_ID=$(gh api "repos/$TF_VAR_github_owner/platform-bootstrap" --jq .id)
bash management/access/check.sh bootstrap "$GCP_PROJECT" "$OWNER_ID" "$BOOTSTRAP_ID"
```

The check reads both the provider condition and the service account binding.
It expects one provider in the pool, the exact reviewed claim order, an active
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
cannot publish. When upgrading the reusable workflow, [change the publish rule](https://github.com/platform-factory/platform-access#change-access)
in platform-access first. Publishing fails for as long as the two differ.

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

Both rows are also recorded elsewhere, and that record can undo a change made by hand:

- **Publisher:** first delete the `publish` and `hello-world-publisher` objects in the `platform-access` namespace on the management cluster. Deleting them there leaves the access in Google Cloud, so then run the commands below. Do not sync `access-images` again until a merged change has taken `hello-world-publisher` out of its files, because a sync gives that access back. The check there requires the `publish` rule to stay. Without the other object, nobody can use the rule to act as the publisher.
- **Deployer:** also set `github_login_disabled = true` for [`management/admin`](../README.md#owner-only-access), or the next apply there turns the login back on. That apply also puts back a binding you removed.

```sh
SA="$ACCOUNT@$PROJECT.iam.gserviceaccount.com"
gcloud iam workload-identity-pools providers update-oidc "$PROVIDER" --workload-identity-pool="$POOL" --location=global --project="$PROJECT" --disabled
gcloud iam service-accounts get-iam-policy "$SA" --project="$PROJECT"
gcloud iam service-accounts remove-iam-policy-binding "$SA" --member="$MEMBER" --role=roles/iam.workloadIdentityUser --condition=None --project="$PROJECT"
```

Cancel active runs and review audit logs. Issued tokens can remain usable until
expiry. Local `gcloud auth revoke` and `gcloud auth application-default revoke`
affect local credentials independently and leave GitHub federation configured.
