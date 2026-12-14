# Candidate and approved repositories

This separate, inactive Terraform root plans two new Artifact Registry repositories and
a dedicated candidate publisher. No existing repository, writer or node grant changes.
The backend uses a distinct prefix. A platform administrator selects the protected state
bucket, validates principal IDs and verifies inherited access before any activation.

| Principal | pf-candidates | pf-approved |
|---|---|---|
| Central publisher | Write | None |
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
This root grants no rights over the evidence archive or signing service.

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
terraform init -backend=false
terraform validate
terraform test
python3 -B -m unittest discover -s .
```

## Cut over one publisher

Read the synthetic variables in [the tests](tests/isolated.tftest.hcl). Add only reviewed
numeric repository IDs. For each, supply the independently observed adopter login
(`owner`), numeric organization ID (`owner_id`) and approved full central
commit (`workflow_sha`). Verify the caller’s numeric owner, repository ID and named
owner against GitHub before reviewing this plan. The provider requires both the
adopter-specific `job_workflow_ref` and the matching `job_workflow_sha`. Each
repository receives its own pool and one provider. The provider accepts only a main
push through that workflow. Historical source rebuilds need a separate restricted
trigger. Do not widen this condition to accept dispatch or pull requests.

1. Save existing caller, provider, issuer, mapping, all principals and access readback.
   Use the legacy management access checker for the existing preview. Confirm a single
   provider per new pool and check for leaked inherited rights before cutover.
2. Render the proposed pair with
   `python3 cutover.py OWNER_ID REPOSITORY_ID PREVIOUS_WORKFLOW_AT_SHA NEXT_WORKFLOW_AT_SHA --adopter LOGIN`.
   Both workflow paths must belong to this login. Only the original preview organization
   can use its legacy Hello World workflow. Adopters use two managed publisher pins.
   Verify its exact caller pin and condition against both independently read values
   with `--readback pair.json`. The file contains `repositoryId`, `uses` and `condition`.
3. Pause publication while switching the approved provider and caller. Do not permit
   both revisions together. Set the protected `PF_WORKFLOW_SHA` to match the new pin. Require a successful independent readback, rejected wrong
   workflow, registered test publication and independent evidence import before resuming.
4. On failure, pause again, restore the old pair shown under `reverse`, repeat the
   checks in reverse and retain all prior signed release, rollback and audit records.

The plans do not establish effective cloud privileges. No hosted workflow activation,
registry creation, access test or lifecycle change is part of the local exercise.

Run `terraform test -verbose -json | python3 -B exercise.py` after the mock tests.
This derives a synthetic access matrix from the planned repository policies and
refuses a direct node grant on candidates. Live identity, inherited permissions,
service perimeters and actual pulls require separate verification.
