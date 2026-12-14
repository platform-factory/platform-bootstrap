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
numeric repository and organization IDs with the exact central workflow SHA. Each
repository receives its own pool and one provider. The provider accepts only a main
push through that workflow. Historical source rebuilds need a separate restricted
trigger. Do not widen this condition to accept dispatch or pull requests.

1. Save existing caller, provider, issuer, mapping, all principals and access readback.
   Use the legacy management access checker for the existing preview. Confirm a single
   provider per new pool and check for leaked inherited rights before cutover.
2. Render the proposed pair with
   `python3 cutover.py OWNER_ID REPOSITORY_ID PREVIOUS_WORKFLOW_AT_SHA NEXT_WORKFLOW_AT_SHA`.
   Verify its exact caller pin and condition against both independently read values
   with `--readback pair.json`. The file contains `repositoryId`, `uses` and `condition`.
3. Pause publication while switching the approved provider and caller. Do not permit
   both revisions together. Require a successful independent readback, rejected wrong
   workflow, registered test publication and independent evidence import before resuming.
4. On failure, pause again, restore the old pair shown under `reverse`, repeat the
   checks in reverse and retain all prior signed release, rollback and audit records.

The plans do not establish effective cloud privileges. No hosted workflow activation,
registry creation, access test or lifecycle change is part of the local exercise.

Run `terraform test -verbose -json | python3 -B exercise.py` after the mock tests.
This derives a synthetic access matrix from the planned repository policies and
refuses a direct node grant on candidates. Live identity, inherited permissions,
service perimeters and actual pulls require separate verification.
