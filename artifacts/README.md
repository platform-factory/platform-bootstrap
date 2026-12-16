# Candidate and approved repositories

This separate, inactive Terraform root plans two new Artifact Registry repositories and
a dedicated candidate publisher. No existing repository, writer or node grant changes.
The backend uses a distinct prefix. A platform administrator selects the protected state
bucket, validates principal IDs and verifies inherited access before any activation.

| Principal | pf-candidates | pf-approved |
|---|---|---|
| Central publisher | Write | None |
| Independent signer for OpenBao or Cloud KMS | Read | None |
| Review group | Read | None |
| Independent promoter | Read | Write |
| Node service accounts | None | Read |

Both repositories use immutable tags and Terraform destruction protection. Bindings
are authoritative **only on these new repositories**. Reject an existing destination
before provisioning. Project, folder, organization and group permissions can add
effective rights. Test candidate read success as a reviewer, read failure as each node,
and all applicable inherited grants before changing deployment. Leave the preview
repository and its node grants intact until signed current and rollback releases
are available, deployment checks run independently and the transition is approved.
This root grants no rights over the evidence archive, OpenBao or the HTTPS signing endpoint.

## Choose one signing provider

The [installation profile](../../platform-factory/installer/README.md) selects the
provider. Match that choice, the endpoint, the public key fingerprint and the key
reference to the verified [signed enrollment](../../platform-workflows/MANAGED.md).
Use the enrollment commit as `workflow_sha` for each authorized publisher.
The artifact project is `project`. Supply only the provider, key reference and
signer identity needed for IAM to Terraform. Do not put a token, private key or
service account credential in any of these files.

| Profile provider | Protected reusable workflow | Terraform signing input |
| --- | --- | --- |
| `openbao` | `publish.yml` on GitHub Team or above | Existing dedicated signer email and `openbao://<key>` |
| `gcp-kms` | `publish.yml` on GitHub Team or above | Existing dedicated signer email and an explicit key version in the artifact project |
| `github-native` | `publish-native.yml` on GitHub Enterprise Cloud | Only `signing = { provider = "github-native" }` |

Use one selection for the whole root. A missing selection with any publisher,
an unknown provider or an inconsistent set of fields fails validation. An empty
`publishers` map permits preparation of a signer ahead of enrollment. For OpenBao,
an example Terraform input is

```hcl
signing = {
  provider     = "openbao"
  signer_email = "pf-signer@example-platform.iam.gserviceaccount.com"
  key_ref      = "openbao://platform-builds"
}
```

For Cloud KMS, replace the entire selection with

```hcl
signing = {
  provider     = "gcp-kms"
  signer_email = "pf-signer@example-platform.iam.gserviceaccount.com"
  key_ref      = "gcpkms://projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/versions/3"
}
```

1. Provide an existing workload identity to the separate signing service. Its
   `signer_email` must differ from the shared image publisher, promoter and nodes.
   Keep signing authority, signer impersonation and key administration out of
   GitHub jobs. The signing service reads the candidate by tag and digest.
2. For OpenBao, independently authorize the service for the one Transit key.
   No Google KMS roles or lookups are planned. For native GitHub attestations
   the root grants no signer access to either repository.
3. For Cloud KMS, the operator supplies a dedicated existing asymmetric key.
   Review the [version lookup](https://registry.terraform.io/providers/hashicorp/google/7.42.0/docs/data-sources/kms_crypto_key_version)
   and allow its read with the protected deployment identity. The plan checks
   the exact name, enabled state and `EC_SIGN_P256_SHA256` algorithm. It defines
   a project custom role with only key and version metadata reads, public key
   retrieval and asymmetric signing, matching the [Cosign client](https://github.com/sigstore/sigstore/blob/pkg/signature/kms/gcp/v1.11.2/pkg/signature/kms/gcp/client.go).
   The single member grant binds this role on the selected **CryptoKey**.
   [Cloud KMS permissions](https://docs.cloud.google.com/iam/docs/roles-permissions/cloudkms)
   cover all applicable versions of that key. Check the pinned version and
   SHA-256 fingerprint of the public key's DER SubjectPublicKeyInfo against
   independent records in the signer and verifier. Separate keys are needed
   for IAM isolation between signing authorities.
4. Before enabling a caller, inspect all inherited grants, impersonation rights,
   group membership and effective key access. Verify a real signer read of
   candidates, denied writes, denied reads of approved images and denied signing
   by the publisher, callers, promoter and nodes. Verify old evidence during
   rotation using retained trusted public keys. Pause if any check is inconclusive.

## Prevent inherited candidate reads

The [foundation node grant](../layers/0-foundation/iam.tf) and
[management node grant](../management/core/main.tf) both give their nodes
`roles/artifactregistry.reader` across their project. The management planner
also grants child nodes a project reader in `platform-management/apps/files/plan.py`.
Repository IAM alone cannot undo these grants.

1. Inventory every management and workload node identity. Choose an artifact
   project where those identities have no inherited candidate download rights.
   Inspect project, folder, organization, custom role and group grants. For
   an uncreated repository, review inherited access at the proposed scope.
2. Supply `candidate_access_review` from a protected, independently reviewed
   access report. Set `repository` to the full candidate resource name, map
   every node email in `node_download` to the evaluated outcome, and put the
   report's SHA-256 reference in `receipt_digest`. The plan requires an exact
   node set, the correct project and a `denied` result for every node.
   [The mock variables](tests/isolated.tftest.hcl) show the shape. The root
   validates supplied fields. Use [access.py](access.py) in the protected
   installer to authenticate the report and generate the input immediately
   before each transition. Terraform alone cannot authenticate supplied values.
3. Grant nodes `roles/artifactregistry.reader` on **pf-approved** and on any
   specific preview or platform repositories they still need. Keep the live
   preview available. For a shared project with a broad node reader, separately
   approve and test the replacement repository grants first, then remove the
   overlapping grant at its source and recheck effective access. A change to a
   repository policy cannot narrow that grant. This root leaves it unchanged.
4. Before routing builds, repeat the readback using the actual repositories.
   Require a successful reviewer pull from **pf-candidates**, a denied pull
   there as each node and a successful **pf-approved** pull as each intended
   node. Check unrelated principals and retained current and rollback images.
   Stop migration if any required result is missing.

The access reviewer signs canonical JSON with purpose
`candidate-effective-download/v1`, the full `repository`, the `node_download`
map and UTC `observedAt` and `expiresAt` timestamps. Supply the signed
`body` and Base64 `signature` in one file. The reviewer public key and
node inventory come from separate protected configuration. The utility
requires Python 3.11 or later with cryptography 46.0.7. It makes no IAM calls.
Inspect the [signed test](test_access.py) for the exact record format.

```sh
python3 -I -B access.py "$RECEIPT" "$PUBLIC_KEY" "$PROJECT" "${NODE_EMAILS[@]}"
```

## Exercise locally

Use a scratch checkout and a trusted Terraform binary. Backend-disabled initialization
downloads the provider matching the lock file. The tests use a mock provider throughout.

```sh
terraform fmt -check -recursive
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
terraform test -verbose -json | python3 -B exercise.py
python3 -B -m unittest discover -s .
```

## Cut over one publisher

Read the synthetic variables in [the tests](tests/isolated.tftest.hcl). Add only reviewed
numeric repository IDs. For each, supply the independently observed adopter login
(`owner`), numeric organization ID (`owner_id`) and approved full central
commit (`workflow_sha`). Verify the caller’s numeric owner, repository ID and named
owner against GitHub before reviewing this plan. The provider requires both the
adopter-specific `job_workflow_ref` and the matching `job_workflow_sha`. Each
repository receives its own pool and one provider. The provider accepts only a
private repository push to main through that workflow on a GitHub-hosted runner.
Historical source rebuilds need a separate restricted
trigger. Do not widen this condition to accept dispatch or pull requests.

1. Save existing caller, provider, issuer, mapping, all principals and access readback.
   Use the legacy management access checker for the existing preview. Confirm a single
   provider per new pool and check for leaked inherited rights before cutover.
2. Render the proposed pair, for example when changing from native attestations
   to OpenBao. Supply a full `owner/platform-workflows/.github/workflows/file.yml@sha`
   for each workflow. Only the original preview organization can use
   `legacy-preview` for its Hello World workflow.

   ```sh
   python3 -B cutover.py "$OWNER_ID" "$REPOSITORY_ID" "$PREVIOUS" "$NEXT" \
     --adopter "$LOGIN" --previous-provider github-native --next-provider openbao
   ```

   Repeat with `--readback pair.json`. Supply `repositoryId`, `uses`, `condition`
   and `provider` from independent reads of the private caller, live Google
   provider and verified enrollment. Using the rendered proposal as readback
   cannot prove a deployment. OpenBao and Cloud KMS share a workflow file,
   so check the signed provider choice and public key separately.
3. Pause publication while switching the approved provider and caller. Do not permit
   both revisions together. Set the protected `PF_WORKFLOW_SHA` to match the new pin. Require a successful independent readback, rejected wrong
   workflow, registered test publication and independent evidence import before resuming.
4. On failure, pause again, restore the old pair shown under `reverse`, repeat the
   checks in reverse and retain all prior signed release, rollback and audit records.

The plans do not establish effective cloud privileges. No hosted workflow activation,
registry creation, access test or lifecycle change is part of the local exercise.

The [offline exercise](exercise.py) checks each of the three planned trust
conditions against the cutover tool and verifies direct repository access for
the signer, publisher, promoter, reviewer, node and an unrelated principal.
Live identity, inherited permissions, service perimeters and actual pulls
require separate verification.
