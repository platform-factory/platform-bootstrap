# Check keyless access

The deployment and publishing jobs each exchange a GitHub OpenID Connect token through a dedicated
[Workload Identity Federation provider](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines).
No laptop session or service account key is required for CI.

| Service account | Pool and provider | Trusted event on `main` | Authority |
| --- | --- | --- | --- |
| `pf-deployer` | `pf-github/bootstrap` | Manual dispatch of [management.yml](../../.github/workflows/management.yml) in `platform-bootstrap` | Management Terraform, state and cluster administration |
| `pf-image-publisher` | `pf-images/publish` | Push in an [approved repository](https://github.com/platform-factory/platform-access/blob/main/images/publish.yaml) through its pinned [publish workflow](https://github.com/platform-factory/platform-workflows) | Writer on the `workloads` Artifact Registry repository, including all images there |

Protect every caller branch and review workflow changes. Keep billing, downstream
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

For the [pinned installer](../README.md#repeat-deployments-from-github), the management identity check obtains a temporary credential and verifies that it can list state objects without running Terraform. Inspect its summary on GitHub.

```sh
# From the installation readiness guide checkout, after staging the local bundle
./pf plan --component identity
./pf install --live --component identity --approve "$REVIEWED_DIGEST"
gh run list -R "$TF_VAR_github_owner/platform-bootstrap" --workflow management.yml --branch main --limit 5
```

For image publishing, inspect a successful run on `main` first. Check the caller, workflow commit, digest and scan evidence. A pull request cannot publish. Follow the [workflow upgrade order](https://github.com/platform-factory/platform-workflows#restrict-publication) when changing a pin.

```sh
gh run list -R "$TF_VAR_github_owner/hello-world" --branch main --event push --limit 5
```

**A rerun can deploy an image.** A successful publish creates a new tag. [Hello World's caller](https://github.com/platform-factory/hello-world/blob/main/.github/workflows/publish.yml) can write that tag to development. The shared tools promote tags in separate pull requests.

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

**Choose the scope before revoking access.** Removing one repository's grant leaves the other publishers active. Disabling the image provider stops new exchanges for every publisher. The deployer uses a separate provider.

Use an authorized administrator login. Confirm the management cluster context, project, account and exact member against the [reviewed configuration](https://github.com/platform-factory/platform-access/blob/main/images/publish.yaml). Keep policy output private. Pause `access-images` syncs during emergency changes. The Config Connector records below use `deletion-policy: abandon`. Removing a record stops reconciliation but leaves the Google Cloud permission in place.

### Revoke one publishing repository

1. Remove only the affected `<service>-publisher` IAMPolicyMember in the `platform-access` namespace on the management cluster. Leave the shared `publish` provider and other callers in place.
2. Set `PROJECT` to the registry project and `ACCOUNT` to `pf-image-publisher`. Read the account policy.

```sh
SA="$ACCOUNT@$PROJECT.iam.gserviceaccount.com"
gcloud iam service-accounts get-iam-policy "$SA" --project="$PROJECT"
```

3. Set `MEMBER` to the exact repository principal set from the unconditional binding. Verify its repository ID, then remove that binding.

```sh
gcloud iam service-accounts remove-iam-policy-binding "$SA" --member="$MEMBER" --role=roles/iam.workloadIdentityUser --condition=None --project="$PROJECT"
```

4. Confirm that the binding is gone and the other approved callers still have access. Before syncing again, [remove that repository's grant and provider authorization in Git](https://github.com/platform-factory/platform-access#let-a-service-publish-its-image). A sync of the old revision can restore its access.

### Suspend all publishers

Remove the `publish` IAMWorkloadIdentityPoolProvider record in the management cluster's `platform-access` namespace first. Set `PROJECT` to the registry project, `POOL` to `pf-images` and `PROVIDER` to `publish`. Disable the shared provider and verify its state.

```sh
gcloud iam workload-identity-pools providers update-oidc "$PROVIDER" --workload-identity-pool="$POOL" --location=global --project="$PROJECT" --disabled
```

Keep `access-images` paused. A sync can recreate the record and restore the provider. Before restoring publication, review every repository binding, the workflow pins and the [live comparison](https://github.com/platform-factory/platform-access#what-the-comparison-reads).

### Suspend management deployment

An owner sets `github_login_disabled = true` in [management/admin](../README.md#owner-only-access) and reviews and applies that change. To disable new exchanges immediately, use the provider command above with the **management project**, pool `pf-github` and provider `bootstrap`. Record the change in Terraform too. The next apply can re-enable the login or restore a binding removed by hand.

### After revocation

Cancel active runs and review audit logs. Issued tokens can remain usable until
expiry. Local `gcloud auth revoke` and `gcloud auth application-default revoke`
affect local credentials independently and leave GitHub federation configured.
