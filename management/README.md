# Bootstrap a management cluster

[See the project layout](https://github.com/platform-factory/platform-factory/blob/main/docs/diagrams/management.md) before choosing a state bucket. Development and staging each have a separate environment request. Both use this management foundation.

This is the management foundation for [ADR-0026](https://github.com/platform-factory/platform-factory/blob/main/docs/adr/0026-management-and-domain-boundaries.md). Two Terraform roots create the management cluster and its GitOps installation. The [management repository](https://github.com/platform-factory/platform-management) owns downstream infrastructure. Keep the historical `layers/` states and `scripts/cycle.sh` separate.

| Root | GCS state prefix | Owns |
|---|---|---|
| `management/core` | `management/core` | Private network, Cloud NAT, three registry caches, GKE, node identity, controller identities and their Workload Identity bindings |
| `management/gitops` | `management/gitops` | Argo CD, the `environments` namespace and the `management-root` Application |

The prototype defaults to one zonal `e2-standard-2` node, autoscaling to two. This size prioritises a small footprint. It has no multi-zone availability guarantee. Node, pod and service ranges are `10.240.0.0/24`, `10.241.0.0/19` and `10.242.0.0/22`. Reserve `172.30.255.240/28` for the control plane. Review address overlap before provisioning.

## Prerequisites

- Terraform 1.10 or newer. Use the committed provider locks.
- A dedicated management project with Compute Engine, Kubernetes Engine, Artifact Registry, Cloud Resource Manager, IAM, IAM Credentials, Logging and Monitoring APIs enabled.
- An independently accessible, versioned GCS bucket for both roots. Restrict access to the worker and designated recovery operators. Avoid the old reference project and its state bucket.
- A dedicated deployment service account with short-lived credentials. Use the same credential source for Terraform's GCS backend and Google provider. The worker needs access to the state objects, network and GKE resources, remote registries, service accounts and their identity bindings. Restrict its project IAM grants to the two node roles in `core/main.tf`. Helm needs Kubernetes administration on the management cluster and access to its [GKE DNS endpoint](https://docs.cloud.google.com/kubernetes-engine/docs/how-to/latest/network-isolation).
- GitHub and image access from the cluster, and Helm chart access from the Terraform runner. The management root reads the public `platform-factory/platform-management` repository. Review its `apps` directory and protect the branch before enabling automatic sync. Treat changes to that path as administrative.
- The deployment process must independently protect the parent project, backend and administrative credentials. Do not give the cluster access to its own Terraform state.

## Verify offline

From the repository root, first install the pinned providers. Initialisation can require registry downloads. The tests use Terraform mocks, a placeholder local provider token, Helm 3 and Python 3 with PyYAML. No live credentials are needed.

```sh
terraform -chdir=management/core init -backend=false -lockfile=readonly
terraform -chdir=management/gitops init -backend=false -lockfile=readonly
bash management/check.sh
```

Set `HELM=/path/to/helm` or `PYTHON=/path/to/python3` to select specific executables. These tests cover the proposed configuration, including a mismatched state rejection, and render both seed modes. They cannot demonstrate cloud authorisation, controller convergence or DNS connectivity.

## Initialise and apply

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
terraform -chdir=management/gitops init -reconfigure -lockfile=readonly -backend-config="bucket=$TF_VAR_state_bucket"
terraform -chdir=management/gitops plan -out=tfplan
terraform -chdir=management/gitops apply tfplan
```

The GitOps root checks the core project and controller IDs, connects through DNS and uses an ephemeral Google credential to avoid recording its access token in Terraform state. It installs Argo CD before registering its first Application. The Application follows `apps` on `main` with automatic sync and self-healing enabled by default. Pruning is disabled. Argo CD's built-in administrator is disabled. Verify the Application, repository revision and controller readiness using your authorised cluster context. A successful Helm release only confirms seed installation.

## Recovery

Use `TF_VAR_auto_sync=false` **before** restoring a new root. Revoke or pause old downstream writers independently. Pausing the root alone cannot stop child Applications that already exist. Compare cloud resource IDs, recover credentials and state, and verify ownership before re-enabling sync. The root has no cascading-delete finalizer. Protect workload projects and durable resources independently of Terraform lifecycle controls.

## Repeat deployments from GitHub

Use **Management foundation** on `main`. The default `identity` check obtains a short-lived service account access token and verifies read access to the state bucket. Select `core` or `gitops` to plan. Only select apply after checking the change. The workflow refuses replacement and deletion plans.

Set repository variables `GCP_PROJECT`, `GCP_STATE_BUCKET` (the project ID followed by `-state`), `GCP_DEPLOYER` (the `pf-deployer` service account) and `GCP_PROVIDER` (the full provider resource name using the project number). The identity administrator configures [GitHub federation](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines) outside Terraform. Restrict the provider to the numeric organisation and repository IDs, the exact management workflow on main, and manual dispatch. Bind the repository ID principal set to the service account through `roles/iam.workloadIdentityUser`. Keep this pool dedicated to the deployment trust. Protect workflow edits and main merges as privileged operations.

Scope state access to the dedicated bucket. Management needs network, GKE and image management in its project, creation and administration of the three management identities, and permission to bind only the node service account and image reader roles. Keep downstream project creation and billing authority with the independently administered management controller. The CI path requires no service account JSON key or user refresh token. A local operator using impersonation still needs a valid personal session.
