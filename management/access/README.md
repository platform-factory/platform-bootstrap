# Check keyless access

The deployment and publishing jobs each exchange a GitHub OpenID Connect token through a dedicated
[Workload Identity Federation provider](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines).
CI requires no laptop session or service account key.

In an emergency, go to the [Revoke access](#revoke-access) section of this page.

The following table lists the two service accounts and what each one trusts:

| Service account | Pool and provider | Trusted event on `main` | Authority |
| --- | --- | --- | --- |
| `pf-deployer` | `pf-github/bootstrap` | Manual dispatch of [`management.yml`](../../.github/workflows/management.yml) in `platform-bootstrap` | Management Terraform, state, and cluster administration |
| `pf-image-publisher` | `pf-images/publish` | Push in an [approved repository](https://github.com/platform-factory/platform-access/blob/main/images/publish.yaml) through its pinned [publish workflow](https://github.com/platform-factory/platform-workflows) | Writer on the `workloads` Artifact Registry repository, including all images there |

Protect every caller branch, and review workflow changes. Keep billing, downstream project creation, and Identity and Access Management (IAM) federation administration separate. Don't give the publisher any state or cluster privileges.

## Image publication and download identities

Publication and download use different identities. The publisher writes to the shared `workloads` repository. The [`platform-access` repository](https://github.com/platform-factory/platform-access) lists who can do each, and the management cluster applies it as its own identity, `pf-platform-access`. An administrator starts each sync by hand.

A cluster's machines can download every image in the `workloads` repository, so keep sensitive images in a separate one. The application service account has a separate purpose. Its domain data permissions don't come from the node's registry role.

## Inspect without changing access

This check covers the deployer. To check publishing, run the [comparison](https://github.com/platform-factory/platform-access#what-the-comparison-reads) in `platform-access` instead.

You need Bash, jq, the GitHub CLI, and an authenticated gcloud CLI. Your gcloud login needs read access to project metadata, the pools, providers, service accounts, key metadata, and their IAM policies.

To check the deployer's trust, do the following:

1. Set `GCP_PROJECT` and `GCP_IMAGE_PROJECT` from the caller settings.
2. Set `TF_VAR_github_owner` to the same GitHub organization as the [management source](../README.md#select-the-management-source).
3. From the repository root, run the check. Keep identifiers and diagnostic output local.

   ```bash
   : "${TF_VAR_github_owner:?supply the reviewed GitHub organization}"
   export TF_VAR_github_owner
   OWNER_ID=$(gh api "orgs/$TF_VAR_github_owner" --jq .id)
   BOOTSTRAP_ID=$(gh api "repos/$TF_VAR_github_owner/platform-bootstrap" --jq .id)
   bash management/access/check.sh bootstrap "$GCP_PROJECT" "$OWNER_ID" "$BOOTSTRAP_ID"
   ```

   The check reads both the provider condition and the service account binding. It expects one provider in the pool, the exact reviewed claim order, an active identity, and zero user-managed keys. Changed conditions require review, even when they're equivalent.

4. Inspect resource grants separately. The check can't prove a token exchange or rule out broader grants through other roles, groups, projects, or folders.

   ```bash
   gcloud storage buckets get-iam-policy "gs://$GCP_PROJECT-state"
   gcloud artifacts repositories get-iam-policy workloads --location=us-central1 --project="$GCP_IMAGE_PROJECT"
   ```

## Test the GitHub path

For the [pinned installer](../README.md#repeat-deployments-from-github), the management identity check obtains a temporary credential and verifies that it can list state objects without running Terraform. Run the plan first. After you review it, set `REVIEWED_DIGEST` to its exact `--approve` value, start the check, and then inspect the summary on GitHub:

```bash
# From the installation readiness guide checkout, after staging the local bundle
./pf plan --component identity
./pf install --live --component identity --approve "$REVIEWED_DIGEST"
gh run list -R "$TF_VAR_github_owner/platform-bootstrap" --workflow management.yml --branch main --limit 5
```

For image publishing, first inspect a successful run on `main`. Check the caller, workflow commit, digest, and scan evidence. A pull request can't publish. The following command lists recent runs:

```bash
gh run list -R "$TF_VAR_github_owner/hello-world" --branch main --event push --limit 5
```

When you change a pin, follow the [workflow upgrade order](https://github.com/platform-factory/platform-workflows#restrict-publication).

> **Caution:** A rerun can deploy an image. A successful publish creates a new tag. [Hello World's caller](https://github.com/platform-factory/hello-world/blob/main/.github/workflows/publish.yml) can write that tag to development. The shared tools promote tags in separate pull requests.

## Test local recovery access

This test is for an approved operator with a valid gcloud login and [impersonation rights](https://docs.cloud.google.com/docs/authentication/use-service-account-impersonation) on the deployer. Restrict impersonation to one command:

```bash
gcloud storage ls "gs://$GCP_PROJECT-state" --impersonate-service-account="pf-deployer@$GCP_PROJECT.iam.gserviceaccount.com" >/dev/null
```

This command uses the local gcloud CLI identity. Local Terraform typically uses separate [Application Default Credentials (ADC)](https://docs.cloud.google.com/docs/authentication/provide-credentials-adc). Both can expire independently. A local test bypasses GitHub's trust conditions.

> **Warning:** Never copy ADC, a service account key, or a bearer token into CI.

## Revoke access

Before you revoke access, choose the scope:

- **One publishing repository:** [remove that repository's grant](#revoke-one-publishing-repository). The other publishers stay active.
- **All publishers:** [disable the image provider](#suspend-all-publishers). This stops new exchanges for every publisher.
- **Management deployment:** [disable the deployer's provider](#suspend-management-deployment). It's separate from the image provider.

Then prepare to make the change:

1. Sign in as an authorized administrator.
2. Confirm the management cluster context, project, account, and exact member against the [reviewed configuration](https://github.com/platform-factory/platform-access/blob/main/images/publish.yaml). Keep policy output private.
3. Pause `access-images` syncs during emergency changes.

> **Warning:** Removing a Config Connector record doesn't revoke access. The records in the following procedures use `deletion-policy: abandon`. Removing a record stops reconciliation but leaves the Google Cloud permission in place. After you remove a record, complete the rest of the procedure.

After any of these procedures, [cancel active runs and review audit logs](#complete-the-revocation). Issued tokens can remain usable until they expire.

### Revoke one publishing repository

1. On the management cluster, in the `platform-access` namespace, remove only the affected `SERVICE-publisher` `IAMPolicyMember` record, where `SERVICE` is the affected service. Leave the shared `publish` provider and other callers in place.
2. Set `PROJECT` to the registry project and `ACCOUNT` to `pf-image-publisher`.
3. Read the account policy:

   ```bash
   SA="$ACCOUNT@$PROJECT.iam.gserviceaccount.com"
   gcloud iam service-accounts get-iam-policy "$SA" --project="$PROJECT"
   ```

4. In the policy output, find the unconditional binding. Set `MEMBER` to the exact principal set of the affected repository, and verify its repository ID.
5. Remove only that repository's binding:

   ```bash
   gcloud iam service-accounts remove-iam-policy-binding "$SA" --member="$MEMBER" --role=roles/iam.workloadIdentityUser --condition=None --project="$PROJECT"
   ```

6. Confirm that the binding is gone and that the other approved callers still have access.
7. Before you sync again, [remove that repository's grant and provider authorization in Git](https://github.com/platform-factory/platform-access#let-a-service-publish-its-image). A sync of the old revision can restore its access.

### Suspend all publishers

1. On the management cluster, in the `platform-access` namespace, remove the `publish` `IAMWorkloadIdentityPoolProvider` record. Do this first.
2. Set `PROJECT` to the registry project, `POOL` to `pf-images`, and `PROVIDER` to `publish`.
3. Disable the shared provider:

   ```bash
   gcloud iam workload-identity-pools providers update-oidc "$PROVIDER" --workload-identity-pool="$POOL" --location=global --project="$PROJECT" --disabled
   ```

4. Verify the provider's state.
5. Keep `access-images` paused. A sync can recreate the record and restore the provider.

Before you restore publication, review every repository binding, the workflow pins, and the [live comparison](https://github.com/platform-factory/platform-access#what-the-comparison-reads).

### Suspend management deployment

An owner suspends management deployment in Terraform. To stop new exchanges immediately, start with step 1. Otherwise, start with step 3.

1. Set `PROJECT` to the management project, `POOL` to `pf-github`, and `PROVIDER` to `bootstrap`.
2. To disable the provider, run only the command in step 3 of [Suspend all publishers](#suspend-all-publishers). Keep the values from step 1 of this procedure.
3. Have an owner set `github_login_disabled = true` in [`management/admin`](../README.md#owner-only-access), review the change, and apply it.

Don't skip step 3. The next apply can re-enable the login or restore a binding that was removed by hand.

### Complete the revocation

1. Cancel active runs. Issued tokens can remain usable until they expire.
2. Review audit logs.

The local `gcloud auth revoke` and `gcloud auth application-default revoke` commands affect local credentials independently. They leave GitHub federation configured.
