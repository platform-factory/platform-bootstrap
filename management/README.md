# Bootstrap a management cluster

For a current fork, use the [trusted Terraform runner](#select-the-management-source). For the older pinned installer, use the administrator `pf` command from the [installation guide](https://github.com/platform-factory/platform-factory/blob/main/installer/README.md). It supplies a request ID, reviewed branch commit and target digest for each dispatch. The workflow rechecks these before requesting a Google token. This candidate requires private main, pinned sources and manual sync. The local CLI prepares a plan and observes the hosted run. Terraform applies run only on the hosted worker.

[See the project layout](https://github.com/platform-factory/platform-factory/blob/main/docs/diagrams/management.md) before choosing a state bucket. The reference deployment uses the same management foundation for [five separate environment requests](https://github.com/platform-factory/platform-management#environments).

This is the management foundation for [ADR-0026](https://github.com/platform-factory/platform-factory/blob/main/docs/adr/0026-management-and-domain-boundaries.md). Two Terraform roots create the management cluster and its GitOps installation. A third records what only an owner may change. The [management repository](https://github.com/platform-factory/platform-management) owns downstream infrastructure.

| Root | GCS state prefix | Owns |
|---|---|---|
| `management/core` | `management/core` | Private network, Cloud NAT, three registry caches, GKE, node identity, controller identities and their Workload Identity bindings |
| `management/gitops` | `management/gitops` | Argo CD, the `environments` namespace and the `management-root` Application |
| [`management/admin`](#owner-only-access) | `management/admin`, in its own bucket | The deployer's rights, GitHub's login to it, the rights of the controller that builds environments, and the identity that applies [platform-access](https://github.com/platform-factory/platform-access) |

The prototype defaults to one zonal `e2-standard-2` Spot node, autoscaling to two. This size prioritises a small footprint. It has no multi-zone availability guarantee, and Google can take a Spot node back at any time. Changes to the environments then wait for a new node, while the environments keep running. [ADR-0030](https://github.com/platform-factory/platform-factory/blob/main/docs/adr/0030-spot-machines-outside-production.md) explains the choice. Node, pod and service ranges are `10.240.0.0/24`, `10.241.0.0/19` and `10.242.0.0/22`. Reserve `172.30.255.240/28` for the control plane. Review address overlap before provisioning.

### Verify both node pools

For a fresh cluster, [the core configuration](core/gke.tf) enables Secure Boot and integrity monitoring on the temporary default pool and the separate `management` pool. The default pool is removed during bootstrap. Its configuration applies at creation only. Terraform ignores later changes to the cluster's `node_config`, so this change leaves existing clusters in place.

Start observing before the core apply. In Compute Engine, check each pool's VM while it exists and record the pool, instance ID, observation time and both Shielded VM settings. If you miss the temporary VM, mark its settings unverified. Wait for the `management` pool and its private nodes to be Ready before starting GitOps. The cluster can briefly report `RUNNING` between pools.

## Prerequisites

- Terraform 1.10 or newer, or 1.11 for the offline tests. Use the committed provider locks.
- A dedicated management project with Compute Engine, Kubernetes Engine, Artifact Registry, Cloud Billing, Cloud Resource Manager, IAM, IAM Credentials, Logging and Monitoring APIs enabled.
- An independently accessible, versioned GCS bucket for `core` and `gitops`. Restrict access to the worker and designated recovery operators. Avoid the old reference project and its state bucket.
- A second versioned GCS bucket for `admin` that only an owner can reach. The deployer can rewrite everything in the first one.
- A dedicated deployment service account with short-lived credentials. Use the same credential source for Terraform's GCS backend and Google provider. The worker needs access to the state objects, network and GKE resources, remote registries, service accounts and their identity bindings. Restrict its project IAM grants to the two node roles in `core/main.tf`. Helm needs Kubernetes administration on the management cluster and access to its [GKE DNS endpoint](https://docs.cloud.google.com/kubernetes-engine/docs/how-to/latest/network-isolation).
- GitHub and image access from the cluster, and Helm chart access from the Terraform runner. Maintain `platform-bootstrap` and `platform-management` in the same adopter organization on GitHub.com. Review the `apps` directory and protect management changes as administrative operations.
- The deployment process must independently protect the parent project, backend and administrative credentials. Do not give the cluster access to its own Terraform state.

## Verify offline

From the repository root, first install the pinned providers. Initialisation can require registry downloads. The tests use Terraform mocks, a placeholder local provider token, Helm 3 and Python 3 with PyYAML. No live credentials are needed.

```sh
terraform -chdir=management/core init -backend=false -lockfile=readonly
terraform -chdir=management/gitops init -backend=false -lockfile=readonly
terraform -chdir=management/admin init -backend=false -lockfile=readonly
bash management/check.sh
```

Set `HELM=/path/to/helm` or `PYTHON=/path/to/python3` to select specific executables. The tests check the planned Secure Boot and integrity monitoring settings for both pools, state mismatch, both seed modes, source validation, the workflow preflight and the limits in `admin`. Live verification is still needed for VM settings, Git access, cloud authorisation, controller convergence and DNS connectivity.

## Select the management source

| Input | Trusted Terraform runner | Management foundation workflow |
|---|---|---|
| Adopter organization | `TF_VAR_github_owner` | GitHub supplies `github.repository_owner` from the bootstrap repository |
| Reviewed management commit | `TF_VAR_management_revision` | Repository variable `MANAGEMENT_REVISION` |
| Automatic reconciliation | `TF_VAR_auto_sync` defaults to `false` | Keep `MANAGEMENT_AUTO_SYNC=false` for the hosted workflow |

The chart builds `https://github.com/<owner>/platform-management.git` and pins `apps` to the specified 40-character lowercase commit SHA. The chart passes the same organization as `gitOwner` to the management apps. Use a lowercase name of 1–39 ASCII characters starting with a letter, with digits and single internal hyphens allowed. The workflow normalizes its GitHub owner to lowercase. The organization and commit are required. Branch names, URLs in the owner field and the all-zero revision are refused. If you copied this project, supply your own organization: `platform-factory` is accepted, and would install from our repositories. The hosted workflow still refuses it. Verify the numeric repository identity and commit against an independently approved record before supplying these values. A format check alone cannot verify ownership or the existence of a commit.

For private repositories, provision scoped read access for Argo CD separately and confirm a fresh read of that exact commit before enabling sync. This root supplies no Git credential. Keep private credentials outside chart values, Git and Terraform state. Verify the workload cluster's separate fleet source before enabling the installer.

## Initialise and apply

**For a current fork**, use a trusted Terraform runner and the [management source](#select-the-management-source) you reviewed. The administrator CLI for the older installer [selects the management commit from its own manifest](https://github.com/platform-factory/platform-factory/blob/main/installer/dispatch.py). Keep its [hosted steps](#fresh-hosted-apply) with that version.

For empty state, initialize the `core` backend below first. Limit the first reviewed plan to the three service accounts using the [same targets as the identity stage](../.github/workflows/management.yml), `google_service_account.nodes` and `google_service_account.controller`. Apply that plan. Have a separate identity administrator verify all three account IDs against protected state and grant the required bindings before the full plan. The [binding helper](access/bind-deployer.sh) assumes a project named `<prefix>-mgmt` and a bucket named `<prefix>-mgmt-state`.

Once those bindings are in place, run full plans for `core` and then `gitops`. Keep automatic sync off until the owner has [prepared access](#owner-only-access).

From the repository root, supply `TF_VAR_project_id` and `TF_VAR_state_bucket` as environment variables on the trusted runner. Set `TF_VAR_region` and `TF_VAR_zone` together when overriding `us-central1` and `us-central1-a`. The cluster defaults to `pf-management`. Always use the default Terraform workspace.

```sh
: "${TF_VAR_project_id:?supply the management project}"
: "${TF_VAR_state_bucket:?supply the protected backend bucket}"
terraform -chdir=management/core init -reconfigure -lockfile=readonly -backend-config="bucket=$TF_VAR_state_bucket"
terraform -chdir=management/core plan -out=tfplan
terraform -chdir=management/core apply tfplan
terraform -chdir=management/core output
```

Validate the project, cluster, endpoint and service account outputs. Confirm all changes in each plan before applying. The [namespaced Config Connector identity](https://docs.cloud.google.com/config-connector/docs/how-to/install-manually) uses `cnrm-system/cnrm-controller-manager-environments`. The installer uses `environments/child-installer`. Both bindings wait for the cluster workload pool. The independent administrator controls downstream privileges for `kcc_email` and `installer_email`. No service account keys are required.

```sh
: "${TF_VAR_github_owner:?supply the approved GitHub organization}"
: "${TF_VAR_management_revision:?supply the reviewed platform-management commit}"
terraform -chdir=management/gitops init -reconfigure -lockfile=readonly -backend-config="bucket=$TF_VAR_state_bucket"
terraform -chdir=management/gitops plan -out=tfplan
terraform -chdir=management/gitops apply tfplan
```

The GitOps root checks the core project and controller IDs, connects through DNS and uses an ephemeral Google credential to avoid recording its access token in Terraform state. It installs Argo CD before registering its first Application. Pruning and Argo CD's built-in administrator are disabled. Verify the Application, repository access, revision and controller readiness using your authorised cluster context. A successful Helm release only confirms seed installation. The hosted installation workflow refuses automatic sync. A separately authorized direct Terraform plan can enable reconciliation and self-healing of the pinned revision. Never enable it during a disposable rehearsal. To change commits, review and update the management pin through this same process.

## Owner-only access

`management/admin` records rights that the deployer must not be able to change, because they include its own. An organization owner runs it with their own login, never with the deployer's and never from GitHub. Its state goes in the bucket that only an owner can reach. Supply its variables from a private file outside Git, because they include your folder, billing account and email address.

Run it after `core` and before the first management sync. These must exist first:

- from `core`: the controller accounts and the cluster's identity pool
- made by hand: the `workloads` registry, the `pf-image-publisher` account, the `pf-images` pool and its `publish` provider. [Check keyless access](access/README.md) describes them.

`github_login_disabled` has no default. Set it to `false` if you [deploy from GitHub](#repeat-deployments-from-github), and to `true` if you do not.

```sh
terraform -chdir=management/admin init -reconfigure -lockfile=readonly -backend-config="bucket=$OWNER_STATE_BUCKET"
terraform -chdir=management/admin plan -var-file=/private/path/admin.tfvars -out=tfplan
terraform -chdir=management/admin apply tfplan
```

Where these rights already exist, the first plan must import them and say `0 to change`. Stop if it would change or destroy anything. For a new installation, keep the lines in [imports.tf](admin/imports.tf) for what you made by hand before this step, such as the deployer account and GitHub's login, and delete the others. Terraform cannot adopt what does not exist, or create what does.

`pf-platform-access` can give or take away two roles, the ones the machines use, for anyone, in the environment projects. It can change no other role there. It also decides who may upload and download service images. That is enough to change what production runs, so treat a sync of platform-access as an administrative action. Whoever controls the management cluster can use this identity too, and the deployer administers that cluster.

## Recovery

Use `TF_VAR_auto_sync=false` **before** restoring a new root. Revoke or pause old downstream writers independently. Pausing the root alone cannot stop child Applications that already exist. Compare cloud resource IDs, recover credentials and state, and verify ownership before re-enabling sync. The root has no cascading-delete finalizer. Protect workload projects and durable resources independently of Terraform lifecycle controls.

## Repeat deployments from GitHub

The hosted instructions here describe the pinned installer. For a fork that uses a different management commit, use the [trusted runner](#initialise-and-apply).

Dispatch **Management foundation** on protected private `main` from the [administrator CLI](https://github.com/platform-factory/platform-factory/blob/main/installer/README.md#6-install-the-management-foundation-under-change-control). A manual form submission lacks the CLI's reviewed target digest and deadline. The `identity` check obtains a short-lived service account access token and verifies read access to the state bucket. Select `core` or `gitops` to plan. Only select apply after checking the change. The workflow refuses replacement and deletion plans.

Set repository variables `GCP_PROJECT`, `GCP_STATE_BUCKET` (the project ID followed by `-state`), `GCP_DEPLOYER` (the `pf-deployer` service account) and `GCP_PROVIDER` (the full provider resource name using the project number). An administrator first makes [GitHub federation](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines) by hand, because this workflow needs it to run `core`. After that, [`management/admin`](#owner-only-access) records it. Set `github_login_disabled = false` there, or this workflow cannot sign in. Restrict the provider to the numeric organisation and repository IDs, the exact management workflow on main, and manual dispatch. Bind the repository ID principal set to the service account through `roles/iam.workloadIdentityUser`. Keep this pool dedicated to the deployment trust. Protect workflow edits and main merges as privileged operations.

Scope state access to the dedicated bucket. Management needs network, GKE and image management in its project, creation and administration of the three management identities, and permission to bind only the node service account and image reader roles. Keep downstream project creation and billing authority with the independently administered management controller. The CI path requires no service account JSON key or user refresh token. A local operator using impersonation still needs a valid personal session.

### Fresh hosted apply

For a disposable trial, follow the [management rehearsal](https://github.com/platform-factory/platform-factory/blob/main/installer/lifecycle.md) from the start. Record the baseline before enabling the workflow. Use the installer's expiring grants at each stage and skip the direct bindings below.

For a persistent installation with empty state, first check federation and then plan and apply **core-identities** in Management foundation. This targets only the three Terraform-owned service accounts. The workstation never applies Terraform. Wait for federation and IAM propagation before retrying a failed identity check.

A trusted identity administrator with read access to the protected state bucket checks all three account IDs against their Terraform records. Run from a trusted checkout with shell tracing disabled.

```sh
bash management/access/bind-deployer.sh "$GCP_PROJECT" check
# Review the missing bindings, then grant them only on these accounts.
bash management/access/bind-deployer.sh "$GCP_PROJECT" apply
bash management/access/bind-deployer.sh "$GCP_PROJECT" check
```

The check returns nonzero for missing grants or an identity mismatch. The deployer needs permission to attach the management node account and to manage the two controller identity bindings. Project-level conditions based on account email alone failed the first GKE create in rehearsal. Keep this operation outside the CI identity. Always follow the targeted step with a full **core** plan and apply, then **gitops**. Use a full plan on routine runs. The project, the state buckets, the image registry and the first setup of federation are made by hand. An owner then applies [`management/admin`](#owner-only-access) with their own login. It records federation, gives the environments controller its rights and creates the identity that applies [platform-access](https://github.com/platform-factory/platform-access).
