# Values to change: everything tied to the reference environment

> **Earlier single-cluster setup.** This page belongs to the M5 cold-start test. For the domain architecture, use [management](../management/) and [its access guide](../management/access/). Never run the single-cluster teardown against management.

> **Status: a draft dated 2026-11-30, written from the repositories. No
> stand-up has been run from it.** Nobody has changed these values and built
> the platform with the result. Whether the list is complete is known only by
> reading, not by running ([STAND-UP.md](STAND-UP.md#not-known-until-someone-runs-it)).
> The build remains "meant to be read, argued with and copied in part, not
> installed" ([platform-factory `README.md:15-16`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/README.md#L15-L16)).
>
> *2026-12-01, evening:* corrected after a third cold read: the Makefile
> row is an Override, and the repositories' own offline checks are listed.
> Still nothing on this page has been run.
>
> *2026-12-01, later:* corrected after a second cold read: when each kind of
> row is written, what the search can and cannot confirm, and the pinned
> commit of this repository. Still nothing on this page has been run.
>
> *2026-12-01:* corrected after a cold read of the three pages on that date.
> Changed in substance: which rows wait on Google Cloud (only
> `podSecurityVersion`, now set in STAND-UP step 10b), the `region` row's
> list of places, the commit the relative links were checked against, and one
> citation. Still nothing on this page has been run.

## Pinned commits

Line numbers drift, so every link to another repository below is a permalink
at one of these commits. Links into `platform-bootstrap` are relative: they
resolve against whatever commit of `platform-bootstrap` you have checked out.
The `platform-bootstrap` row below is the commit the three pages were last
checked against. It is always older than the commit that holds the pages you
are reading, because a page cannot name its own commit. When this was written, the
commits after it had changed these three pages and nothing else;
`git diff --stat a8284b9 HEAD` shows whether that still holds.

| Repository | Commit read |
|---|---|
| `platform-bootstrap` | `a8284b9bfca7aa7d1728ab45b6d1de277e1c8fba` |
| `platform-roles` | `eb42cc19fe9c563a32762bb9e52fdcf3d89a132d` |
| `platform-config` | `0124fd28cd83148c30f1f127ae89a297dcee6220` |
| `systems` | `87e9d412ddf80393563e25c8717643c1401b6bfd` |
| `edge-config` | `dcc272a8ea37111515a57424eb70b3c0ddac6744` |
| `svc-hello` | `8e8491c925c14d05628e42fbc2392555afd9d53e` |
| `.github` (evidence only) | `3b00f5fd6416984252a7218c95c214834d2bf940` |
| `platform-factory` (evidence only) | `4c3e6d1ca49874878c65a5722434304dc585608a` |

## How to read this page

Each value is one of:

- **TF var**: a Terraform variable with a default. Override it in that
  layer's `terraform.tfvars` (gitignored); editing the default is not needed.
- **TF var, no default**: a Terraform variable you must set in
  `terraform.tfvars`.
- **Override**: a script or Makefile variable with a default you can override
  on the command line (`PROJECT_ID=… ./scripts/cycle.sh`, `make PROJECT=…`).
- **Literal**: text in a committed file that must be edited in your copy.

Placeholders: `<org>` your GitHub organization, `<project_id>` your GCP
project id, `<domain>` your Workspace or Cloud Identity domain,
`<edge_domain>` the public DNS name you delegate (the reference uses
`ref.thecloudgeek.io`, a subdomain of its Workspace domain; yours need not
be), `<region>` (`us-central1` unless you change it, below).

**When to edit.** Every row of kind Literal is written before the first push
(STAND-UP step 0), from values you choose, except `podSecurityVersion`, which
is read from your cluster in STAND-UP step 10b. Rows of kind TF var go into a
gitignored `terraform.tfvars` at the STAND-UP step that names them (steps 2,
5, 6, 7 and 9) and are never pushed: `gke_security_group` waits for step 5,
and `node_locations` is set only after a stock-out. Rows of kind Override are
environment variables given on the command line, not edits. Four rows describe their value as a
Terraform output (`network`, `googleServiceAccount`, `externalZone`,
`internalZone`); each output is a fixed string built from your project id,
the network name or the edge domain, so you can write it before the output
exists, in the form the row gives [I].

Every value in `platform-config/environments/reference.yaml` is also written
in Terraform; the two are kept in step by review, not by a mechanism
([platform-config `environments/reference.yaml:22-25`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L22-L25)). The rows below pair them.

## 1. GitHub organization name (`platform-factory`)

| Where | Kind | Reference value | Set to |
|---|---|---|---|
| [`layers/3-argocd/variables.tf:16`](../layers/3-argocd/variables.tf#L16) | TF var (`root_app_repo_url`) | `https://github.com/platform-factory/platform-config` | `https://github.com/<org>/platform-config`, in `layers/3-argocd/terraform.tfvars` |
| [`scripts/cycle.sh:181`](../scripts/cycle.sh#L181) | Override (`SYSTEMS_REPO`) | `platform-factory/systems` | `<org>/systems` on every `cycle.sh` call |
| [`.github/CODEOWNERS:1`](../.github/CODEOWNERS#L1) | Literal | `@platform-factory/platform` | `@<org>/platform` |
| [platform-roles `.github/CODEOWNERS:5`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/CODEOWNERS#L5) | Literal | `@platform-factory/security` | `@<org>/security` |
| [platform-config `apps/config-connector.yaml:24`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/config-connector.yaml#L24) | Literal | `repoURL: https://github.com/platform-factory/platform-config` | `https://github.com/<org>/platform-config` |
| [platform-config `apps/edge.yaml:31`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge.yaml#L31) | Literal | the same | the same |
| [platform-config `apps/kyverno.yaml:43`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/kyverno.yaml#L43) | Literal | the same | the same |
| [platform-config `apps/kyverno-policies.yaml:62`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/kyverno-policies.yaml#L62) | Literal | the same | the same |
| [platform-config `apps/systems.yaml:52`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/systems.yaml#L52) | Literal | `repoURL: https://github.com/platform-factory/systems` | `https://github.com/<org>/systems` |
| [platform-config `apps/systems.yaml:78`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/systems.yaml#L78) | Literal | `repoURL: …/platform-factory/platform-config` | `…/<org>/platform-config` |
| [platform-config `apps/systems.yaml:90`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/systems.yaml#L90) | Literal | `repoURL: …/platform-factory/systems` | `…/<org>/systems` |
| [platform-config `apps/edge-routes.yaml:58-59`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L58-L59) | Literal (the `edge` AppProject's `sourceRepos`) | `…/platform-factory/edge-config`, `…/platform-factory/platform-config` | `…/<org>/edge-config`, `…/<org>/platform-config` |
| [platform-config `apps/edge-routes.yaml:89`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L89) | Literal | `repoURL: …/platform-factory/edge-config` | `…/<org>/edge-config` |
| [platform-config `apps/edge-routes.yaml:112`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L112) | Literal | `repoURL: …/platform-factory/platform-config` | `…/<org>/platform-config` |
| [platform-config `apps/edge-routes.yaml:128`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L128) | Literal | `repoURL: …/platform-factory/edge-config` | `…/<org>/edge-config` |
| [platform-config `apps/edge-routes.yaml:160`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L160) | Literal | `repoURL: …/platform-factory/edge-config` | `…/<org>/edge-config` |
| [platform-config `apps/edge-routes.yaml:183`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L183) | Literal | `repoURL: …/platform-factory/platform-config` | `…/<org>/platform-config` |
| [platform-config `apps/edge-routes.yaml:199`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L199) | Literal | `repoURL: …/platform-factory/edge-config` | `…/<org>/edge-config` |
| [platform-config `environments/reference.yaml:57`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L57) | Literal (`platformConfigRepo`) | `https://github.com/platform-factory/platform-config` | `https://github.com/<org>/platform-config` |
| [platform-config `.github/workflows/charts.yml:35`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/.github/workflows/charts.yml#L35) | Literal | `repository: platform-factory/systems` | `<org>/systems` |
| [platform-config `.github/CODEOWNERS:1`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/.github/CODEOWNERS#L1) | Literal | `@platform-factory/platform` | `@<org>/platform` |
| [systems `tenants/svc-hello.yaml:55`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-hello.yaml#L55) | Literal (`spec.owner.repo`), in the file added by pull request in step 11 | `platform-factory/svc-hello` | `<org>/svc-hello` |
| [systems `tenants/svc-ledger.yaml:60`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-ledger.yaml#L60) | Literal | `platform-factory/svc-ledger` | **delete the file** in your first push ([GITHUB-SETUP.md](GITHUB-SETUP.md#3-the-six-repositories-create-fresh-edit-push-once)) |
| [systems `.github/CODEOWNERS:1`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/.github/CODEOWNERS#L1) | Literal | `@platform-factory/platform` | `@<org>/platform` |
| [edge-config `.github/workflows/check.yml:45`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/workflows/check.yml#L45) | Literal | `repository: platform-factory/systems` | `<org>/systems` |
| [edge-config `.github/CODEOWNERS:1-2`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/CODEOWNERS#L1-L2) | Literal | `@platform-factory/platform`, `@platform-factory/security` | `@<org>/platform`, `@<org>/security` |
| [svc-hello `.github/workflows/validate.yml:308`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L308) | Literal | `repository: platform-factory/platform-config` | `<org>/platform-config` |
| [svc-hello `.github/workflows/validate.yml:315`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L315) | Literal | `repository: platform-factory/systems` | `<org>/systems` |
| [svc-hello `.github/CODEOWNERS:1`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/CODEOWNERS#L1) | Literal | `@platform-factory/platform` | `@<org>/platform` |

`platform-config`'s README lists the same fifteen `apps/` lines, the
environment line, the workflow and CODEOWNERS ([platform-config `README.md:458-467`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L458-L467)).

## 2. GCP project id (`platform-factory-ref`)

Choose a project id that is free; project ids are global
([`layers/0-foundation/variables.tf:1-5`](../layers/0-foundation/variables.tf#L1-L5)). The state bucket is derived from
it as `<project_id>-tfstate` in every layer ([`layers/0-foundation/main.tf:7-9`](../layers/0-foundation/main.tf#L7-L9)).

| Where | Kind | Reference value | Set to |
|---|---|---|---|
| [`layers/0-foundation/variables.tf:4`](../layers/0-foundation/variables.tf#L4) | TF var (`project_id`) | `platform-factory-ref` | `<project_id>` in `layers/0-foundation/terraform.tfvars` |
| [`layers/1-network/variables.tf:4`](../layers/1-network/variables.tf#L4) | TF var (`project_id`, locates the state bucket) | the same | the same, in `layers/1-network/terraform.tfvars` |
| [`layers/1-network/variables.tf:10`](../layers/1-network/variables.tf#L10) | TF var (`network_name`) | `platform-factory-ref` | optional; any name. If changed, change `network` in `reference.yaml` too |
| [`layers/2-cluster/variables.tf:4`](../layers/2-cluster/variables.tf#L4) | TF var (`project_id`) | `platform-factory-ref` | `<project_id>` in `layers/2-cluster/terraform.tfvars` |
| [`layers/2-cluster/variables.tf:10`](../layers/2-cluster/variables.tf#L10) | TF var (`cluster_name`) | `platform-factory-ref` | optional; `cycle.sh` reads the name from state ([`scripts/cycle.sh:762-765`](../scripts/cycle.sh#L762-L765)) |
| [`layers/3-argocd/variables.tf:4`](../layers/3-argocd/variables.tf#L4) | TF var (`project_id`) | `platform-factory-ref` | `<project_id>` in `layers/3-argocd/terraform.tfvars` |
| [`scripts/cycle.sh:173`](../scripts/cycle.sh#L173) | Override (`PROJECT_ID`; `BUCKET` derives from it) | `platform-factory-ref` | `<project_id>` on every `cycle.sh` call |
| [platform-roles `terraform/providers.tf:20`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/terraform/providers.tf#L20) | TF var (`project_id`) | `platform-factory-ref` | `<project_id>` in `platform-roles/terraform/terraform.tfvars` |
| [platform-config `environments/reference.yaml:28`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L28) | Literal (`projectID`) | `platform-factory-ref` | `<project_id>` |
| [platform-config `environments/reference.yaml:45`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L45) | Literal (`network`) | `projects/platform-factory-ref/global/networks/platform-factory-ref` | `projects/<project_id>/global/networks/<network_name>`; layer 1's `network_path` output ([`layers/1-network/outputs.tf:124-127`](../layers/1-network/outputs.tf#L124-L127)), which is this string, so write it at step 0 (`<network_name>` is `platform-factory-ref` unless you set it in step 7) |
| [platform-config `config-connector/configconnector.yaml:32`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/config-connector/configconnector.yaml#L32) | Literal (`googleServiceAccount`) | `config-connector@platform-factory-ref.iam.gserviceaccount.com` | `config-connector@<project_id>.iam.gserviceaccount.com`; layer 0's `config_connector_service_account_email` output, which is this address (account id `config-connector`, [`layers/0-foundation/iam.tf:109`](../layers/0-foundation/iam.tf#L109)), so write it at step 0 |
| [svc-hello `k8s/deployment.yaml:132`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/k8s/deployment.yaml#L132) | Literal (Cloud SQL Auth Proxy instance) | `platform-factory-ref:us-central1:svc-hello-main` | `<project_id>:<region>:svc-hello-main` |
| [svc-hello `k8s/deployment.yaml:225`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/k8s/deployment.yaml#L225) | Literal (`DB_USER`) | `svc-hello@platform-factory-ref.iam` | `svc-hello@<project_id>.iam` |
| [svc-hello `Makefile:24`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L24) | Override (`PROJECT`) | `platform-factory-ref` | `make … PROJECT=<project_id>` on every `make` call, as STAND-UP step 13 does. Not an edit for step 0: the default may stay |

The registry paths that carry the project id are in section 5.

## 3. DNS zone (`ref.thecloudgeek.io`)

| Where | Kind | Reference value | Set to |
|---|---|---|---|
| [`layers/1-network/variables.tf:117`](../layers/1-network/variables.tf#L117) | TF var (`edge_domain`; not in the example tfvars) | `ref.thecloudgeek.io` | `<edge_domain>` in `layers/1-network/terraform.tfvars` |
| [platform-config `environments/reference.yaml:72`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L72) | Literal (`externalZone`) | `ref.thecloudgeek.io` | `<edge_domain>`; layer 1's `edge_domain` output |
| [platform-config `environments/reference.yaml:73`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L73) | Literal (`internalZone`) | `internal.ref.thecloudgeek.io` | `internal.<edge_domain>`; layer 1's `edge_internal_domain` output |

Layer 1 builds the private zone as `internal.` in front of `edge_domain`
([`layers/1-network/dns.tf:29-33`](../layers/1-network/dns.tf#L29-L33)); keep `internalZone` equal to it. The
parent DNS host is outside every repository: the reference's is named only
in comments and descriptions ([`layers/1-network/variables.tf:115`](../layers/1-network/variables.tf#L115),
[`layers/1-network/dns.tf:1-8`](../layers/1-network/dns.tf#L1-L8)).

## 4. Workspace or Cloud Identity domain, and group addresses (`thecloudgeek.io`)

| Where | Kind | Reference value | Set to |
|---|---|---|---|
| [platform-config `environments/reference.yaml:36`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L36) | Literal (`orgDomain`) | `thecloudgeek.io` | `<domain>` |
| [`layers/0-foundation/variables.tf:37-56`](../layers/0-foundation/variables.tf#L37-L56) | TF var (`gke_security_group`), default null; example in [`layers/0-foundation/terraform.tfvars.example:22`](../layers/0-foundation/terraform.tfvars.example#L22) | `gke-security-groups@thecloudgeek.io` (commented example) | `gke-security-groups@<domain>` once the group exists (STAND-UP step 5) |

The group addresses are built from `orgDomain` by the charts, so no group
address is a literal on the path: team `payments` becomes
`payments@<orgDomain>` in the RoleBinding, the registry writer grant, the
ConfigMap and each database's two Cloud SQL grants
([platform-config `charts/system/templates/access.yaml:3`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/access.yaml#L3), [platform-config `charts/system/templates/registry.yaml:4`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/registry.yaml#L4),
[platform-config `charts/system/templates/configmap.yaml:22`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/configmap.yaml#L22), [platform-config `charts/system/templates/argocd.yaml:3`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/argocd.yaml#L3),
[platform-config `charts/claims/templates/databases.yaml:72`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/claims/templates/databases.yaml#L72)). The groups you must create
are `gke-security-groups@<domain>` and `payments@<domain>` (STAND-UP step 4).
The team name `payments` itself ([systems `tenants/svc-hello.yaml:50`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-hello.yaml#L50)) is a choice,
not an environment value; keep it or rename it together with the group.

## 5. Registry and image paths

The base is `<region>-docker.pkg.dev/<project_id>`, which layer 0 publishes
as `artifact_registry_base` ([`layers/0-foundation/outputs.tf:21-24`](../layers/0-foundation/outputs.tf#L21-L24)).
Layer 3 builds Argo CD's image paths from that output, so it holds no literal
([`layers/3-argocd/argocd.tf:14-42`](../layers/3-argocd/argocd.tf#L14-L42)).

| Where | Kind | Reference value | Set to |
|---|---|---|---|
| [platform-config `environments/reference.yaml:52`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L52) | Literal (`registryBase`, where each System's repository lives) | `us-central1-docker.pkg.dev/platform-factory-ref` | `<region>-docker.pkg.dev/<project_id>` |
| [platform-config `environments/reference.yaml:53`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L53) | Literal (`dockerHubRemote`, the Jobs' pull-through cache) | `us-central1-docker.pkg.dev/platform-factory-ref/docker-hub` | `<region>-docker.pkg.dev/<project_id>/docker-hub` |
| [platform-config `apps/kyverno.yaml:65`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/kyverno.yaml#L65) | Literal (Kyverno's image registry, the ghcr.io remote) | `us-central1-docker.pkg.dev/platform-factory-ref/ghcr-io` | `<region>-docker.pkg.dev/<project_id>/ghcr-io` |
| [svc-hello `k8s/deployment.yaml:204`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/k8s/deployment.yaml#L204) | Literal (`svc-hello`'s image) | `us-central1-docker.pkg.dev/platform-factory-ref/svc-hello/svc-hello:3870e4c` | `<region>-docker.pkg.dev/<project_id>/svc-hello/svc-hello:<tag>`. Edit the path before the first push and keep the reference tag `3870e4c` for now: the Makefile's placeholder `REPLACE_ME` turns `svc-hello`'s check red on `main` ([svc-hello `.github/workflows/validate.yml:96-101`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L96-L101)). The tag is set in step 13 by `make set-image`, which matches only a line that already names your path ([svc-hello `Makefile:74`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L74)) |
| [svc-hello `Makefile:23-27`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L23-L27) | Override (`REGION`, `PROJECT`, `REGISTRY`, `REPO`, `IMAGE`) | derived from `PROJECT` | pass `PROJECT=<project_id>` |

Not adopter values: `gcr.io/cloud-sql-connectors/cloud-sql-proxy`
([svc-hello `k8s/deployment.yaml:93`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/k8s/deployment.yaml#L93)), `gcr.io/distroless/…` in the Dockerfile and
the Config Connector operator image ([platform-config `config-connector/configconnector-operator.yaml:3484`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/config-connector/configconnector-operator.yaml#L3484))
are public upstream images pulled directly.

## 6. Anything else

| Where | Kind | Reference value | Set to |
|---|---|---|---|
| [`layers/0-foundation/variables.tf:13-17`](../layers/0-foundation/variables.tf#L13-L17) | TF var, no default (`billing_account`) | not in any repository (gitignored tfvars) | your billing account id |
| [`layers/0-foundation/variables.tf:19-29`](../layers/0-foundation/variables.tf#L19-L29) | TF var (`org_id`, `folder_id`), default null | not recorded | your organization or folder, or neither (STAND-UP step 2) |
| [`layers/0-foundation/variables.tf:31-35`](../layers/0-foundation/variables.tf#L31-L35) | TF var (`region`) | `us-central1` | optional, and changing it is not a listed, checked path. If changed: `region` and `registryLocation` and the two registry paths in `reference.yaml` ([platform-config `environments/reference.yaml:32`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L32), [platform-config `environments/reference.yaml:51-53`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L51-L53)), the Kyverno registry in `apps/kyverno.yaml` ([platform-config `apps/kyverno.yaml:65`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/kyverno.yaml#L65)), `REGION` in `cycle.sh` ([`scripts/cycle.sh:176`](../scripts/cycle.sh#L176)) and the Makefile ([svc-hello `Makefile:23`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L23)), `jumpbox_zone` ([`layers/1-network/variables.tf:82-86`](../layers/1-network/variables.tf#L82-L86)), the claim's `region` ([svc-hello `claims.yaml:32`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/claims.yaml#L32)) and the claims schema's enum ([platform-config `charts/claims/values.schema.json:81`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/claims/values.schema.json#L81)), the connection name and the image line in `deployment.yaml` ([svc-hello `k8s/deployment.yaml:132`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/k8s/deployment.yaml#L132), [svc-hello `k8s/deployment.yaml:204`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/k8s/deployment.yaml#L204)). These checks keep `us-central1` and are not on any list: `svc-hello`'s image-tag step greps for `image: us-central1-docker.pkg.dev` and fails on another region ([svc-hello `.github/workflows/validate.yml:102`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L102)); `platform-config`'s check 7 feeds a claim with `"region": "us-central1"` and expects that region on the instance ([platform-config `scripts/check_charts.py:487`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/scripts/check_charts.py#L487), [platform-config `scripts/check_charts.py:510`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/scripts/check_charts.py#L510)), whatever your `claims.yaml` says. More test claims name `us-central1` and pass only while the schema's enum lists it ([platform-config `scripts/check_charts.py:352`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/scripts/check_charts.py#L352), [platform-config `scripts/check_charts.py:1183`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/scripts/check_charts.py#L1183), `tests/charts/cases.yaml` lines 200-299, [svc-hello `.github/checks/must-fail.yaml:8`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/checks/must-fail.yaml#L8) and lines 13 and 18). Found by `git grep -n us-central1` in the six repositories at the pinned commits; `systems`, `edge-config` and `platform-roles` hold none. This page recommends keeping `us-central1` [I] |
| [`layers/2-cluster/terraform.tfvars.example:13-18`](../layers/2-cluster/terraform.tfvars.example#L13-L18) | TF var (`node_locations`), default null | unset | set only after a stock-out |
| [platform-config `environments/reference.yaml:104`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L104) | Literal (`podSecurityVersion`) | `v1.36` | your cluster's minor version, read with `kubectl version` and set by pull request in STAND-UP step 10b, the one row that waits for the cluster ([platform-config `environments/reference.yaml:99-103`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L99-L103)) |
| [platform-config `environments/reference.yaml:91`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L91) and [platform-config `environments/reference.yaml:97`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L97) | Literal (`privateServicesRange`, `proxyOnlyRange`) | `10.60.0.0/16`, `10.40.0.0/23` | unchanged unless you change layer 1's `psa_range_*` or `proxy_only_cidr` |
| [`scripts/cycle-results.tsv`](../scripts/cycle-results.tsv) | Literal (data) | 91 rows of the reference build's cycles | optional. For a first stand-up keep it as it is (this page's choice [I]; STAND-UP step 10 says what to do with the rows `up` adds); or empty it to the header row in your copy so cycle numbers and the adoption check's memory are yours (STAND-UP step 15) |

**Files to keep out of your first push** (not values, but tied to the
reference build's state): `systems/tenants/svc-hello.yaml`,
`svc-hello/claims.yaml`, `edge-config/external/svc-hello/hello-internal.yaml`
(added back by pull request in steps 11, 12 and 14), and
`systems/tenants/svc-ledger.yaml` (deleted).

## Do not change

**`platform.thecloudgeek.io`.** This is the name of the platform's API group
and label domain, the way `argoproj.io` is Argo CD's; it is not an
environment value, and changing it in one place breaks the label contract
that ties namespaces, Gateways and policies together
([platform-config `README.md:477-485`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L477-L485)). It appears, in code that runs or checks:

- `platform-bootstrap`: Argo CD health keys for the retired engine's kinds
  ([`layers/3-argocd/argocd.tf:189-190`](../layers/3-argocd/argocd.tf#L189-L190)); `cycle.sh`'s guard that reads
  Systems, Databases and tenant Applications by it ([`scripts/cycle.sh:507-509`](../scripts/cycle.sh#L507-L509));
  the alert policy's documentation ([`layers/1-network/edge_alert.tf:80`](../layers/1-network/edge_alert.tf#L80)).
  The hyphenated form `platform-thecloudgeek-io-system` is the same label as
  a Cloud Monitoring key ([`layers/1-network/edge_alert.tf:32`](../layers/1-network/edge_alert.tf#L32)).
- `platform-config`: the ApplicationSets ([platform-config `apps/systems.yaml:69`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/systems.yaml#L69),
  [platform-config `apps/edge-routes.yaml:101`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L101), [platform-config `apps/edge-routes.yaml:172`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/apps/edge-routes.yaml#L172)); the chart
  helpers and templates ([platform-config `charts/system/templates/_helpers.tpl:28-31`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/_helpers.tpl#L28-L31),
  [platform-config `charts/claims/templates/_helpers.tpl:37-38`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/claims/templates/_helpers.tpl#L37-L38), [platform-config `charts/route/templates/_helpers.tpl:24-26`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/route/templates/_helpers.tpl#L24-L26),
  [platform-config `charts/claims/templates/_jobs.tpl:73`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/claims/templates/_jobs.tpl#L73), [platform-config `charts/system/templates/argocd.yaml:24`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/argocd.yaml#L24),
  [platform-config `charts/system/templates/argocd.yaml:107`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/argocd.yaml#L107), [platform-config `charts/system/templates/configmap.yaml:18`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/configmap.yaml#L18),
  [platform-config `charts/system/templates/namespace.yaml:39`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/namespace.yaml#L39)); the tenant schema's
  `apiVersion` ([platform-config `charts/system/values.schema.json:17`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/values.schema.json#L17)); the Gateways
  ([platform-config `edge/templates/gateways.yaml:38`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/edge/templates/gateways.yaml#L38), [platform-config `edge/templates/gateways.yaml:65`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/edge/templates/gateways.yaml#L65));
  three Kyverno policies ([platform-config `kyverno/policies/deny-edge-objects.yaml:82`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/kyverno/policies/deny-edge-objects.yaml#L82),
  [platform-config `kyverno/policies/deny-raw-cloud-resources.yaml:80`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/kyverno/policies/deny-raw-cloud-resources.yaml#L80),
  [platform-config `kyverno/policies/require-system-label.yaml:62`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/kyverno/policies/require-system-label.yaml#L62), and more lines in the
  same files); the check script ([platform-config `scripts/check_charts.py:602`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/scripts/check_charts.py#L602),
  [platform-config `scripts/check_charts.py:809`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/scripts/check_charts.py#L809)); three fixture tenants under `tests/charts/tenants/`.
- `systems`: every tenant file's `apiVersion` ([systems `tenants/svc-hello.yaml:29`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-hello.yaml#L29)),
  the check ([systems `scripts/check_tenants.py:63`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/scripts/check_tenants.py#L63)) and 24 lines in 23 fixture files under
  `tests/check-fixtures/`.
- `svc-hello`: three denial examples under `docs/c07-denials/`.
- `edge-config` and `platform-roles`: none.

**Attribution.** `NOTICE` and `CITATION.cff` in each repository name the
original repositories (for example [`NOTICE:6`](../NOTICE#L6), [`CITATION.cff:11-12`](../CITATION.cff#L11-L12)).
Keep the [original attribution](../NOTICE) and [citation metadata](../CITATION.cff) when changing environment values.

**Test data that does not reach the cloud.** `platform-roles`' two must-fail
fixtures carry the reference project id as a variable default
([platform-roles `tests/must-fail/condition-text-differs/terraform/providers.tf:20`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/tests/must-fail/condition-text-differs/terraform/providers.tf#L20),
[platform-roles `tests/must-fail/unconditioned-project-iam/terraform/providers.tf:20`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/tests/must-fail/unconditioned-project-iam/terraform/providers.tf#L20));
`svc-hello`'s unit test uses `svc-hello@platform-factory-ref.iam` as sample
input ([svc-hello `main_test.go:112`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/main_test.go#L112), [svc-hello `main_test.go:123`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/main_test.go#L123)); `test-cycle.sh` feeds
`platform-factory-ref-nat` as a sample name ([`scripts/test-cycle.sh:120`](../scripts/test-cycle.sh#L120)).
Changing them is harmless and unnecessary [I].

**`svc-hello`'s Go module path**, `github.com/platform-factory/svc-hello`
([svc-hello `go.mod:1`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/go.mod#L1)). It is a module name, not a fetch location; nothing fetches
it [I].

**Names that are the same in every environment:** `edge-external`,
`edge-internal`, `edge-ref-wildcard`, `ref-public`, `ref-internal`,
`config-connector`, `gke-nodes`, the remote repository ids `docker-hub`,
`quay-io`, `ghcr-io`, `ecr-public`, `registry-k8s-io`. They are names inside
your project, set by layer 0 and layer 1, and the environment file and charts
refer to them by these names ([platform-config `environments/reference.yaml:80-81`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L80-L81)).

## Counts, and the search that produced them

The search, run in each repository at the pinned commit, over tracked files
that are not documentation (`*.md`, `LICENSE` and the architecture diagram
`docs/architecture/*.drawio` excluded):

```
git grep -n -I -E 'platform-factory/|platform-factory-ref|thecloudgeek\.io' \
  -- . ':!*.md' ':!LICENSE' ':!docs/architecture/*'
```

Each hit is one line. "Comment" includes Python docstrings, help text and
error-message text that change no behaviour (for example
[edge-config `scripts/check_routes.py:111`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/scripts/check_routes.py#L111), [svc-hello `main.go:101`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/main.go#L101)). "Attribution" is
`NOTICE` and `CITATION.cff`. "Test data" is the fixtures above.

| Repository | Must change | Do not change: API group | Do not change: attribution | Do not change: test data or module path | Comment | Total hits |
|---|---|---|---|---|---|---|
| `platform-bootstrap` | 11 | 6 | 3 | 1 | 26 | 47 |
| `platform-roles` | 2 | 0 | 3 | 2 | 0 | 7 |
| `platform-config` | 27 | 37 | 3 | 0 | 3 | 70 |
| `systems` | 3 | 27 | 3 | 0 | 7 | 40 |
| `edge-config` | 3 | 0 | 3 | 0 | 6 | 12 |
| `svc-hello` | 7 | 3 | 3 | 3 | 9 | 25 |
| **All six** | **53** | **73** | **18** | **6** | **51** | **201** |

How the must-change hits map to the tables above: `platform-bootstrap`'s
eleven are the six `project_id`/name defaults, `edge_domain`,
`root_app_repo_url`, `cycle.sh`'s two overrides and CODEOWNERS.
`platform-config`'s 27 are fifteen `apps/` lines, eight lines of
`environments/reference.yaml`, `configconnector.yaml`, `apps/kyverno.yaml:65`,
the workflow and CODEOWNERS. `systems`' three are the two tenant files' `repo`
lines and CODEOWNERS. `edge-config`'s three are the workflow and the two
CODEOWNERS lines. `svc-hello`'s seven are three `deployment.yaml` lines, the
Makefile default (an Override: counted because the search matches it, not a
line you must edit), two workflow lines and CODEOWNERS. Values that do not match
the search (`billing_account`, `gke_security_group`, `podSecurityVersion`,
`region`) are in section 6.

The search cannot tell you that you are finished. After every edit on this
page it still returns hits: the Terraform defaults you override in
`terraform.tfvars` and do not edit, the Override defaults, test data and
comments. A cold read on 2026-12-01 counted 149 hits left of the 201, and a
second count with the same edits, made for this page, gave the same 149
(46 / 6 / 44 / 28 / 8 / 17). To check your copy, go down the tables row by
row, then run the repositories' own checks.

**Checks you can run on your edited copies before the first push.** They
are the commands the repositories' workflows run. None needs a cloud account
or a cluster. All need `python3` with PyYAML except the last; the two marked
also need Helm 3.19.x. Keep the six copies side by side in one folder [I].

- `platform-roles`: `python3 scripts/check_roles.py`
  ([platform-roles `.github/workflows/check.yml:34`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/workflows/check.yml#L34)).
- `systems`: `python3 scripts/check_tenants.py`
  ([systems `.github/workflows/check.yml:65`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/.github/workflows/check.yml#L65)). It reports `tenants/ is missing` until
  STAND-UP step 11.
- `edge-config`: `python3 scripts/check_routes.py --systems ../systems`
  ([edge-config `.github/workflows/check.yml:56`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/workflows/check.yml#L56)).
- `platform-config` (Helm): `HELM=/path/to/helm-3.19.x python3 scripts/check_charts.py --systems ../systems`
  ([platform-config `README.md:380-381`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L380-L381)). It stops early until step 11
  (STAND-UP step 0, "Expected red checks").
- `svc-hello` (Helm), from the folder that holds the copies:
  `python3 svc-hello/.github/scripts/check_claims.py --platform-config platform-config --systems systems`
  ([svc-hello `.github/workflows/validate.yml:333-334`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L333-L334)). It fails until steps 11 and 12.
- `platform-bootstrap`: `bash scripts/test-cycle.sh`
  ([`scripts/test-cycle.sh:22`](../scripts/test-cycle.sh#L22)).

The cold reads of 2026-12-01 ran these on edited copies: the failures named
above appeared while the three files were left out, and every check passed
once they were back. Only the last one was run again for this page.
