# Bootstrap a management cluster

This folder is the management foundation for [architecture decision record (ADR) 0026](https://github.com/platform-factory/platform-factory/blob/main/docs/adr/0026-management-and-domain-boundaries.md). Two Terraform roots create the management cluster and its GitOps installation. A third records what only an owner can change. The [management repository](https://github.com/platform-factory/platform-management) owns downstream infrastructure.

Choose the path that matches your copy:

- **Current fork:** use the [trusted Terraform runner](#select-the-management-source).
- **Older pinned installer:** use the administrator `pf` command from the [installation guide](https://github.com/platform-factory/platform-factory/blob/main/installer/README.md).

For each dispatch, the `pf` command supplies a request ID, a reviewed branch commit, and a target digest. The workflow rechecks these before it requests a Google token. This candidate requires private `main`, pinned sources, and manual sync. The local `pf` command prepares a plan and observes the hosted run. Terraform applies run only on the hosted worker.

Before you choose a state bucket, see the [project layout](https://github.com/platform-factory/platform-factory/blob/main/docs/diagrams/management.md). The reference deployment uses the same management foundation for [five separate environment requests](https://github.com/platform-factory/platform-management#environments).

The following table lists the three Terraform roots:

| Root | Cloud Storage state prefix | Owns |
|---|---|---|
| `management/core` | `management/core` | Private network, Cloud NAT, three registry caches, Google Kubernetes Engine (GKE), node identity, controller identities, and their Workload Identity bindings |
| `management/gitops` | `management/gitops` | Argo CD, the `environments` namespace, and the `management-root` Application |
| [`management/admin`](#owner-only-access) | `management/admin`, in its own bucket | The deployer's rights, GitHub's login to it, the rights of the controller that builds environments, and the identity that applies [`platform-access`](https://github.com/platform-factory/platform-access) |

The prototype defaults to one zonal `e2-standard-2` Spot node and autoscales to two. This size prioritizes a small footprint. It has no multi-zone availability guarantee, and Google can take a Spot node back at any time. Changes to the environments then wait for a new node, while the environments keep running. For more information about this choice, see [ADR-0030](https://github.com/platform-factory/platform-factory/blob/main/docs/adr/0030-spot-machines-outside-production.md).

The cluster uses the following address ranges. Before you provision it, review them for address overlap, and reserve the control plane range.

- Nodes: `10.240.0.0/24`
- Pods: `10.241.0.0/19`
- Services: `10.242.0.0/22`
- Control plane: `172.30.255.240/28`

## Verify both node pools

For a fresh cluster, [the core configuration](core/gke.tf) enables Secure Boot and integrity monitoring on the temporary default pool and the separate `management` pool. Terraform removes the default pool during bootstrap. The default pool's configuration applies at creation only. Terraform ignores later changes to the cluster's `node_config`, so these settings leave existing clusters in place.

To verify the settings, do the following:

1. Start observing before you apply `core`.
2. In Compute Engine, check each pool's VM while it exists. Record the pool, instance ID, observation time, and both Shielded VM settings. If you miss the temporary VM, mark its settings unverified.
3. Before you start GitOps, wait for the `management` pool and its private nodes to be Ready. The cluster can briefly report `RUNNING` between pools.

## Prerequisites

You need the following tools, projects, and access:

- Terraform 1.10 or later, or 1.11 for the offline tests. Use the committed provider locks.
- A dedicated management project with the following APIs enabled: Compute Engine, Kubernetes Engine, Artifact Registry, Cloud Billing, Cloud Resource Manager, Identity and Access Management (IAM), IAM Credentials, Logging, and Monitoring.
- An independently accessible, versioned Cloud Storage bucket for `core` and `gitops`. Restrict access to the worker and designated recovery operators. Avoid the old reference project and its state bucket.
- A second versioned Cloud Storage bucket for `admin` that only an owner can reach. The deployer can rewrite everything in the first one.
- A dedicated deployment service account with short-lived credentials. Use the same credential source for Terraform's Cloud Storage backend and Google provider.
- Worker access to the state objects, network and GKE resources, remote registries, service accounts, and their identity bindings. Restrict the worker's project IAM grants to the two node roles in `core/main.tf`.
- Kubernetes administration on the management cluster for Helm, and access to the cluster's [GKE DNS endpoint](https://docs.cloud.google.com/kubernetes-engine/docs/how-to/latest/network-isolation).
- GitHub and image access from the cluster, and Helm chart access from the Terraform runner.
- `platform-bootstrap` and `platform-management` in the same adopter organization on GitHub.com. Review the `apps` directory, and protect management changes as administrative operations.
- A deployment process that independently protects the parent project, backend, and administrative credentials. Don't give the cluster access to its own Terraform state.

## Verify offline

The tests use Terraform mocks, a placeholder local provider token, Helm 3, and Python 3 with PyYAML. They need no live credentials. Initialization can require registry downloads.

From the repository root, install the pinned providers, and then run the tests:

```bash
terraform -chdir=management/core init -backend=false -lockfile=readonly
terraform -chdir=management/gitops init -backend=false -lockfile=readonly
terraform -chdir=management/admin init -backend=false -lockfile=readonly
bash management/check.sh
```

To select specific executables, set `HELM=/path/to/helm` or `PYTHON=/path/to/python3`.

The tests check the following:

- The planned Secure Boot and integrity monitoring settings for both pools
- State mismatch
- Both seed modes
- Source validation
- The workflow preflight
- The limits in `admin`

VM settings, Git access, cloud authorization, controller convergence, and DNS connectivity still need live verification.

## Select the management source

The following table shows where each path gets its inputs:

| Input | Trusted Terraform runner | Management foundation workflow |
|---|---|---|
| Adopter organization | `TF_VAR_github_owner` | GitHub supplies `github.repository_owner` from the bootstrap repository |
| Reviewed management commit | `TF_VAR_management_revision` | Repository variable `MANAGEMENT_REVISION` |
| Automatic reconciliation | `TF_VAR_auto_sync` defaults to `false` | Keep `MANAGEMENT_AUTO_SYNC=false` for the hosted workflow |

The chart builds `https://github.com/OWNER/platform-management.git`, where `OWNER` is your organization, and pins `apps` to the specified commit. It passes the same organization as `gitOwner` to the management apps.

The organization and commit are required, and must meet these rules:

- **Organization:** a lowercase name of 1 to 39 ASCII characters that starts with a letter. Digits and single internal hyphens are allowed. URLs are refused. The workflow normalizes its GitHub owner to lowercase.
- **Commit:** a 40-character lowercase commit SHA. Branch names and the all-zero revision are refused.

If you copied this project, supply your own organization. The trusted runner accepts `platform-factory`, and would install from our repositories. The hosted workflow refuses it.

Before you supply these values, verify the numeric repository identity and commit against an independently approved record. A format check alone can't verify ownership or the existence of a commit.

For private repositories, do the following before you enable sync:

1. Provision scoped read access for Argo CD separately. This root supplies no Git credential. Keep private credentials outside chart values, Git, and Terraform state.
2. Confirm a fresh read of that exact commit.

Before you enable the installer, verify the workload cluster's separate fleet source.

<a name="initialise-and-apply"></a>

## Initialize and apply

For a current fork, use a trusted Terraform runner and the [management source](#select-the-management-source) that you reviewed. The administrator `pf` command for the older installer [selects the management commit from its own manifest](https://github.com/platform-factory/platform-factory/blob/main/installer/dispatch.py). Keep its [hosted steps](#fresh-hosted-apply) with that version.

Always use the default Terraform workspace. Keep automatic sync off until the owner has [prepared access](#owner-only-access).

### Set the runner variables

On the trusted runner, set the following environment variables:

- `TF_VAR_project_id`: the management project
- `TF_VAR_state_bucket`: the protected backend bucket
- `TF_VAR_region` and `TF_VAR_zone`: optional overrides for `us-central1` and `us-central1-a`. Set both together.

The cluster name defaults to `pf-management`.

### Create the service accounts for empty state

If the state is empty, create the service accounts and their bindings before the full plan:

1. Initialize the `core` backend with the `init` command in [Apply the core root](#apply-the-core-root).
2. Limit the first plan to the three service accounts. Use the [same targets as the identity stage](../.github/workflows/management.yml): `google_service_account.nodes` and `google_service_account.controller`.
3. Review and apply that plan.
4. Have a separate identity administrator verify all three account IDs against protected state, and then grant the required bindings. The [binding helper](access/bind-deployer.sh) assumes a project named `PREFIX-mgmt` and a bucket named `PREFIX-mgmt-state`, where `PREFIX` is your installation's prefix.

After those bindings are in place, run full plans for `core` and then `gitops`.

### Apply the core root

From the repository root, plan and apply `core`. Before you run the `apply` command, confirm all changes in the plan.

```bash
: "${TF_VAR_project_id:?supply the management project}"
: "${TF_VAR_state_bucket:?supply the protected backend bucket}"
terraform -chdir=management/core init -reconfigure -lockfile=readonly -backend-config="bucket=$TF_VAR_state_bucket"
terraform -chdir=management/core plan -out=tfplan
terraform -chdir=management/core apply tfplan
terraform -chdir=management/core output
```

Validate the project, cluster, endpoint, and service account outputs.

The [namespaced Config Connector identity](https://docs.cloud.google.com/config-connector/docs/how-to/install-manually) uses `cnrm-system/cnrm-controller-manager-environments`. The installer uses `environments/child-installer`. Both bindings wait for the cluster workload pool. The independent administrator controls downstream privileges for `kcc_email` and `installer_email`. No service account keys are required.

### Apply the GitOps root

Set `TF_VAR_github_owner` and `TF_VAR_management_revision` to the [management source](#select-the-management-source) that you reviewed. From the repository root, plan and apply `gitops`. Before you run the `apply` command, confirm all changes in the plan.

```bash
: "${TF_VAR_github_owner:?supply the approved GitHub organization}"
: "${TF_VAR_management_revision:?supply the reviewed platform-management commit}"
terraform -chdir=management/gitops init -reconfigure -lockfile=readonly -backend-config="bucket=$TF_VAR_state_bucket"
terraform -chdir=management/gitops plan -out=tfplan
terraform -chdir=management/gitops apply tfplan
```

The GitOps root checks the core project and controller IDs, and connects through DNS. It uses an ephemeral Google credential to avoid recording its access token in Terraform state. It installs Argo CD before it registers its first Application. Pruning and Argo CD's built-in administrator are disabled.

A successful Helm release confirms only the seed installation. Use your authorized cluster context to verify the Application, repository access, revision, and controller readiness.

The hosted installation workflow refuses automatic sync. A separately authorized direct Terraform plan can enable reconciliation and self-healing of the pinned revision. Never enable it during a disposable rehearsal.

To change commits, review and update the management pin through this same process.

## Owner-only access

`management/admin` records rights that the deployer must not be able to change, because they include its own. An organization owner runs it with their own login, never with the deployer's and never from GitHub.

Run it after `core` and before the first management sync. The following must exist first:

- **From `core`:** the controller accounts and the cluster's identity pool.
- **Made by hand:** the `workloads` registry, the `pf-image-publisher` account, the `pf-images` pool, and its `publish` provider. For more information, see [Check keyless access](access/README.md).

> **Warning:** Where these rights already exist, the first plan must import them and say `0 to change`. If it would change or destroy anything, stop.

To apply the owner-only rights, do the following:

1. Put the variables in a private file outside Git, because they include your folder, billing account, and email address.
2. Set `github_login_disabled`, which has no default. If you [deploy from GitHub](#repeat-deployments-from-github), set it to `false`. If you don't, set it to `true`.
3. For a new installation, edit [`imports.tf`](admin/imports.tf). Keep the lines for what you made by hand before this step, such as the deployer account and GitHub's login. Delete the others. Terraform can't adopt what doesn't exist, or create what does.
4. Set `OWNER_STATE_BUCKET` to the bucket that only an owner can reach.
5. From the repository root, initialize the backend, and then plan and apply. Replace `/private/path/admin.tfvars` with the path of your private file. Review the plan before you run the `apply` command.

   ```bash
   terraform -chdir=management/admin init -reconfigure -lockfile=readonly -backend-config="bucket=$OWNER_STATE_BUCKET"
   terraform -chdir=management/admin plan -var-file=/private/path/admin.tfvars -out=tfplan
   terraform -chdir=management/admin apply tfplan
   ```

`pf-platform-access` can give or take away two roles, the ones that the machines use, for anyone, in the environment projects. It can change no other role there. It also decides who can upload and download service images. That is enough to change what production runs, so treat a sync of `platform-access` as an administrative action. Whoever controls the management cluster can use this identity too, and the deployer administers that cluster.

## Restore the management root

To restore a new root, do the following:

1. Before you restore the root, set `TF_VAR_auto_sync=false`.
2. Revoke or pause old downstream writers independently. Pausing the root alone can't stop child Applications that already exist.
3. Compare cloud resource IDs, recover credentials and state, and verify ownership.
4. Re-enable sync only after you finish those checks.

The root has no cascading-delete finalizer. Protect workload projects and durable resources independently of Terraform lifecycle controls.

## Repeat deployments from GitHub

The hosted instructions in this section describe the pinned installer. For a fork that uses a different management commit, use the [trusted runner](#initialise-and-apply).

### Set up the GitHub login

1. Set the following repository variables:

   - `GCP_PROJECT`: the management project ID
   - `GCP_STATE_BUCKET`: the project ID followed by `-state`
   - `GCP_DEPLOYER`: the `pf-deployer` service account
   - `GCP_PROVIDER`: the full provider resource name, using the project number

2. Have an administrator make [GitHub federation](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines) by hand, because this workflow needs it to run `core`:

   1. Restrict the provider to the numeric organization and repository IDs, the exact management workflow on `main`, and manual dispatch.
   2. Bind the repository ID principal set to the service account through `roles/iam.workloadIdentityUser`.

3. After `core` is applied, have an owner record the federation in [`management/admin`](#owner-only-access). Set `github_login_disabled = false` there, or this workflow can't sign in.

Keep this pool dedicated to the deployment trust. Protect workflow edits and merges to `main` as privileged operations.

### Limit the deployment access

Scope state access to the dedicated bucket. In its project, management needs the following access:

- Network, GKE, and image management
- Creation and administration of the three management identities
- Permission to bind only the node service account and image reader roles

Keep downstream project creation and billing authority with the independently administered management controller. The CI path requires no service account JSON key or user refresh token. A local operator who uses impersonation still needs a valid personal session.

### Dispatch the workflow

Dispatch **Management foundation** on protected private `main` from the [administrator `pf` command](https://github.com/platform-factory/platform-factory/blob/main/installer/README.md#6-install-the-management-foundation-under-change-control). A manual form submission lacks the command's reviewed target digest and deadline.

To check access, and then plan and apply a change, do the following:

1. Run the `identity` check. It obtains a short-lived service account access token and verifies read access to the state bucket.
2. To plan, select `core` or `gitops`.
3. Check the change, and only then select apply. The workflow refuses replacement and deletion plans.

### Fresh hosted apply

For a disposable trial, follow the [management rehearsal](https://github.com/platform-factory/platform-factory/blob/main/installer/lifecycle.md) from the start. Record the baseline before you enable the workflow. Use the installer's expiring grants at each stage, and skip the direct bindings in the following procedure.

The project, the state buckets, the image registry, and the first setup of federation are made by hand. For a persistent installation with empty state, do the following:

1. Check federation. If the identity check fails, wait for federation and IAM propagation before you retry.
2. In **Management foundation**, plan and apply `core-identities`. This targets only the three Terraform-owned service accounts. The workstation never applies Terraform.
3. Have a trusted identity administrator with read access to the protected state bucket check all three account IDs against their Terraform records, and grant the missing bindings. Run these commands from a trusted checkout with shell tracing turned off, and keep this operation outside the CI identity:

   ```bash
   bash management/access/bind-deployer.sh "$GCP_PROJECT" check
   # Review the missing bindings, then grant them only on these accounts.
   bash management/access/bind-deployer.sh "$GCP_PROJECT" apply
   bash management/access/bind-deployer.sh "$GCP_PROJECT" check
   ```

   The check returns nonzero for missing grants or an identity mismatch.

4. Run a full `core` plan and apply. Always follow the targeted step with this step and the next one.
5. Plan and apply `gitops`.
6. Have an owner apply [`management/admin`](#owner-only-access) with their own login. It records federation, gives the environments controller its rights, and creates the identity that applies [`platform-access`](https://github.com/platform-factory/platform-access).

On routine runs, use a full plan.

The deployer needs permission to attach the management node account and to manage the two controller identity bindings. Project-level conditions based on account email alone failed the first GKE create in rehearsal.
