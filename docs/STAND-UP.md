# Standing up the reference build from empty: the ordered runbook

> **Earlier single-cluster setup.** This page belongs to the M5 cold-start test. For the domain architecture, use [management](../management/) and [its access guide](../management/access/). Never run the single-cluster teardown against management.

> **Status: a draft dated 2026-11-30, written from the repositories. No
> stand-up has been run from it.** Nobody has followed these steps, in this
> order, on an empty GitHub organization and an empty billing account. Every
> step carries a label: **[C]** means the reference build's own record says it
> was done and what happened (the citation follows); **[I]** means it was
> worked out by reading code and configuration, and nobody has recorded doing
> it this way. Most steps are [I]. The build is still what its design repo
> says it is: "meant to be read, argued with and copied in part, not
> installed" ([platform-factory `README.md:15-16`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/README.md#L15-L16)), and its FAQ answers "Can I install it or
> run it?" with "No" ([platform-factory `docs/FAQ.md:23-29`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/FAQ.md#L23-L29)). This page does not change
> that. It is the path a reader would have to take to test it.
>
> *2026-12-01:* step 3 changed. Layer 0 now enables the Cloud Identity API,
> so the step is no longer a command typed by hand. Nothing else on this page
> changed, and nothing on it has been run.
>
> *2026-12-01, evening:* corrected after a third cold read: step 0's rule
> for which values wait, what `up` prints with no tenant, the commit built in
> step 13, and smaller wording. Still nothing on this page has been run.
>
> *2026-12-01, later still:* corrected after a second cold read: the author's
> own clones (step 10b), the order of the plan test, sixteen APIs, and smaller
> wording. Still nothing on this page has been run.
>
> *2026-12-01, later:* corrected after a cold read of the three pages on the
> same day. Changed in substance: the commands of steps 2 (state migration),
> 4a (`--display-name`) and 4b (the full delete command); who runs the GitHub
> setup and which values wait, in step 0; a warning in step 2 that the
> Workload Identity binding is expected to fail until the cluster exists, and
> the new sub-steps 10a (apply layer 0 again) and 10b (`podSecurityVersion`);
> the red checks in steps 0 and 11; directories, credentials and citations
> elsewhere. Still nothing on this page has been run.
>
> *2026-12-03:* step 2 now advises where the project sits: under the
> domain's organization, as the reference project is. Before this date it
> left the choice open.

Companion pages: [GITHUB-SETUP.md](GITHUB-SETUP.md) (everything on GitHub
before step 1) and [VALUES-TO-CHANGE.md](VALUES-TO-CHANGE.md) (every value
tied to the reference environment, with permalinks). README line references point to the version reviewed at `cad97cb`. Other local source links follow the current checkout. The [commit list](VALUES-TO-CHANGE.md) identifies the versions of the other repositories.

## Why this page exists

The README's "Runbook: bootstrap from nothing" ([`README.md:199-292`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L199-L292)) covers
the four Terraform layers only. Its section 5 ([`README.md:294-535`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L294-L535)) is the
order that worked for M2 on 2026-09-16, on the retired Crossplane engine and
on a project that already existed, and a dated note at its top says which
parts are old ([`README.md:296-307`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L296-L307)). Nothing written down gives, in one
order, the GitHub side, the Workspace side, the fifth Terraform root in
`platform-roles`, the DNS delegation and the first tenant on the current
engine (Config Connector, fed by Helm charts that only the platform renders).
This page does.

## The target state

`svc-hello` answers through the external edge, with its database, and three
files created it:

1. one tenant file, `tenants/svc-hello.yaml`, in your `systems` repo;
2. one claims file, `claims.yaml`, in your `svc-hello` repo;
3. one route file, `external/svc-hello/<route>.yaml`, in your `edge-config`
   repo, merged with the `security` team's approval given by a GitHub
   identity other than the pull request's author.

## Working assumptions

These are given, not argued here.

1. **Your repositories are public and live in a new GitHub organization of
   your own.** Argo CD is given no repository credential: layer 3 installs it
   with image and health-check values only and creates a root Application
   from a plain URL ([`layers/3-argocd/argocd.tf`](../layers/3-argocd/argocd.tf), [`layers/3-argocd/variables.tf:13-17`](../layers/3-argocd/variables.tf#L13-L17)).
   `scripts/cycle.sh` also counts tenant files through GitHub's API without a
   token ([`scripts/cycle.sh:676-690`](../scripts/cycle.sh#L676-L690)). Private repositories are out of scope.
2. **Six repositories are on the path:** `platform-bootstrap`,
   `platform-roles`, `platform-config`, `systems`, `edge-config`, `svc-hello`.
   The others are not needed; [GITHUB-SETUP.md](GITHUB-SETUP.md#which-repositories-and-why-the-others-are-not-needed)
   gives one line each. One finding: `svc-ledger` is not a dependency of the
   target state, but the reference `systems` repo still holds its tenant
   file, so step 0 removes that file from your copy.
3. **You have at least two GitHub identities.** One authors pull requests.
   The other is in the `security` and `platform` teams and approves. The
   ruleset that requires `security`'s approval on `external/**` is never
   lifted. The reference build never met this condition: one person wrote
   every pull request and was the only member of `security`, and the one
   external route merged after the owner lifted the rule for ten seconds
   ([platform-factory `docs/build-log/m3-approval-boundary.md:131-136`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L131-L136), [platform-factory `docs/build-log/m3-approval-boundary.md:150-155`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L150-L155)).
4. **`platform.thecloudgeek.io` is not your value.** It is the API group and
   label domain the author chose, as `argoproj.io` is Argo's. Leave it.
   [VALUES-TO-CHANGE.md](VALUES-TO-CHANGE.md#do-not-change) lists where it
   appears.
5. **The VPN and the Tailscale tailnet are not needed for the target state**
   (see "What the target state does not need", below).
6. **GitHub plan.** It is not confirmed whether a Free organization can use
   the ruleset rule that requires a team's review by file path. The
   reference organization is on GitHub Enterprise. Run the five-minute test
   in [GITHUB-SETUP.md](GITHUB-SETUP.md#open-item-does-your-plan-allow-the-path-scoped-team-review)
   as soon as the organization exists, before anything else is created in
   it.

## The mental model

Four Terraform layers in this repo build the floor: a project (layer 0), a
network with the edge's DNS zones, addresses and certificate (layer 1), a
GKE cluster (layer 2) and Argo CD (layer 3). Layers 0 and 1 persist. Layers 2
and 3 are torn down between sessions and rebuilt by `scripts/cycle.sh`
([`README.md:48-56`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L48-L56)). A fifth Terraform root, in `platform-roles`, grants the
Config Connector engine its permissions; it is applied by a person, once,
after layer 0, and never by `cycle.sh` ([platform-roles `README.md:60-63`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/README.md#L60-L63)).

Once Argo CD exists it syncs `platform-config`'s `apps/` directory, which
installs Config Connector, Kyverno and its policies, the Gateways, and three
ApplicationSets: one Application set per tenant file in `systems`, and one
per route file in each of `edge-config`'s `external/` and `internal/`
folders ([platform-config `README.md:56-58`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L56-L58), [platform-config `README.md:204-208`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L204-L208)). From then on, everything a team gets arrives
by a merged file, and nothing more is applied by hand.

Three things cannot arrive by a file and sit in their real place below:
Google Groups (a Workspace or Cloud Identity admin task), the DNS delegation
from your parent zone (a task at your DNS host), and the first image push
(no workflow builds images, [svc-hello `Makefile:1-9`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L1-L9)).

## Prerequisites

| Need | Why, and where it is required |
|---|---|
| A Google Cloud billing account you can link a new project to, and permission to do so | Layer 0 links the project to `billing_account`, which has no default ([`layers/0-foundation/variables.tf:13-17`](../layers/0-foundation/variables.tf#L13-L17), [`layers/0-foundation/main.tf:11-23`](../layers/0-foundation/main.tf#L11-L23)). The M2 log names `roles/billing.user` on the billing account for project creation ([platform-factory `docs/build-log/m2-paved-road.md:296-302`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2-paved-road.md#L296-L302)). |
| Permission to create a project (and, if you use an organization, `roles/resourcemanager.projectCreator` on it) | Layer 0 creates the project; `org_id` and `folder_id` default to null ([`layers/0-foundation/variables.tf:19-29`](../layers/0-foundation/variables.tf#L19-L29)). The M2 log names the project-creator role ([platform-factory `docs/build-log/m2-paved-road.md:296-302`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2-paved-road.md#L296-L302)). |
| A Google Workspace or Cloud Identity domain, and an admin of it who can create groups and set group permissions | GKE resolves RBAC only through groups nested in `gke-security-groups@<domain>` ([`layers/0-foundation/variables.tf:37-56`](../layers/0-foundation/variables.tf#L37-L56), [`layers/2-cluster/gke.tf:95-134`](../layers/2-cluster/gke.tf#L95-L134)); the charts turn team `payments` into `payments@<orgDomain>` ([platform-config `charts/system/templates/access.yaml:3`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/access.yaml#L3)); the design repo lists it as a prerequisite ([platform-factory `docs/TRY-IT.md:358-361`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/TRY-IT.md#L358-L361)). |
| A domain you control, whose subdomain you can delegate (an NS record set at your parent DNS host) | Layer 1 creates a public Cloud DNS zone for `edge_domain` and a Google-managed certificate that validates only once the zone is delegated ([`layers/1-network/variables.tf:114-118`](../layers/1-network/variables.tf#L114-L118), [`layers/1-network/edge_certs.tf:14-16`](../layers/1-network/edge_certs.tf#L14-L16), [`layers/1-network/outputs.tf:144-147`](../layers/1-network/outputs.tf#L144-L147)). Layer 1's edge is not optional ([platform-factory `docs/TRY-IT.md:358-361`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/TRY-IT.md#L358-L361)). |
| Terraform >= 1.9 | Every layer's `versions.tf` ([`layers/0-foundation/versions.tf:6-14`](../layers/0-foundation/versions.tf#L6-L14)); the README ([`README.md:122`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L122)). |
| gcloud CLI, with `gcloud auth application-default login` | Every layer's Google provider uses application-default credentials; README ([`README.md:123-126`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L123-L126)). |
| kubectl and `gke-gcloud-auth-plugin` | `cycle.sh` refuses to start without kubectl and verifies by reading Applications ([`scripts/cycle.sh:206-222`](../scripts/cycle.sh#L206-L222), [`README.md:127-139`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L127-L139)). |
| curl | `cycle.sh` counts tenant files with it ([`scripts/cycle.sh:684-690`](../scripts/cycle.sh#L684-L690)). |
| Docker with `buildx`, and `make` | The one image push ([svc-hello `Makefile:49-60`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L49-L60), [`README.md:141-143`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L141-L143)). |
| git and the GitHub CLI `gh` | Copying repositories and applying rulesets ([GITHUB-SETUP.md](GITHUB-SETUP.md)). The `gh` commands there are written for this page [I]. |
| Two GitHub identities: an author, and an approver who is in `security` and `platform` | The `security` team's required review on `external/**` in `edge-config`'s ruleset ([.github `rulesets/edge-config/20261111T215153Z-10-after-workflow-reviewers.json:1`](https://github.com/platform-factory/.github/blob/3b00f5fd6416984252a7218c95c214834d2bf940/rulesets/edge-config/20261111T215153Z-10-after-workflow-reviewers.json#L1)); GitHub does not let an author approve their own pull request ([edge-config `README.md:167-180`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L167-L180)). |
| At least one Google identity that is a member of the team group and is not a project owner, if you want to test team RBAC | A project owner is not a valid RBAC test subject ([`README.md:393-396`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L393-L396)). Not needed for the target state itself [I]. |
| Nothing about where you sit | The control plane is reached by its DNS endpoint and authorized by IAM ([`README.md:144-146`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L144-L146)). |

## The steps

Each step says what to do, where, what it creates, how to tell it worked and
what must already be true. Commands marked "this page's command [I]" are not
in any repository; the repositories give no command for that step.

### Step 0. GitHub, before anything on Google Cloud [I]

- **Do:** everything in [GITHUB-SETUP.md](GITHUB-SETUP.md), in its order:
  create the organization, run the plan test, create the teams `platform`,
  `security` and `authors`, create the six repositories, edit every row of kind Literal in
  [VALUES-TO-CHANGE.md](VALUES-TO-CHANGE.md) except `podSecurityVersion`
  ("Which values wait on Google Cloud" below), push each repository's `main`, and only then apply
  the rulesets.
- **Who:** a *setup identity*, the organization's owner, runs every command
  of GITHUB-SETUP sections 1 to 5. It may be the approver or a third
  identity, never the author: whoever creates the organization becomes its
  owner and whoever creates a team becomes its maintainer, so an author who
  ran the setup would be an owner and in `security`
  ([GITHUB-SETUP.md](GITHUB-SETUP.md#1-the-organization-i)) [I].
- **Which values wait on Google Cloud:** only `podSecurityVersion`, which is
  read from the cluster in step 10b. Every other row of kind Literal in
  VALUES-TO-CHANGE is written now from values you choose (rows of kind TF var
  go into a `terraform.tfvars` at the step that names them, and rows of kind
  Override are environment variables, not edits): the rows described as a Terraform
  output (`googleServiceAccount`, `network`, `externalZone`, `internalZone`)
  are fixed strings built from your project id, the network name and the edge
  domain, and the page gives each one's form [I].
- **Leave three files out of the first push**, because the target state is
  that they arrive by pull request: `systems/tenants/svc-hello.yaml`,
  `svc-hello/claims.yaml` and `edge-config/external/svc-hello/hello-internal.yaml`.
  Also leave out `systems/tenants/svc-ledger.yaml`: it names
  `platform-factory/svc-ledger` and team `checkout` ([systems `tenants/svc-ledger.yaml:59-60`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-ledger.yaml#L59-L60)),
  and with it in place every stand-up would sync that repository and create
  its database. Keep the three files aside; steps 11, 12 and 14 add them back.
  Do not remove them with a pull request after the ruleset exists: the
  `systems` check refuses a removed tenant file whose name is not added to
  `retired.yaml` ([systems `retired.yaml:9-17`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/retired.yaml#L9-L17)), and a retired name cannot be used
  again until a person has deleted the last durable resource carrying it and
  taken the name off the list. The file lists "System names that may not be
  used again yet" ([systems `retired.yaml:1`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/retired.yaml#L1)) and says "A name comes off only after a
  person has deleted the last durable resource carrying it"
  ([systems `retired.yaml:13-14`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/retired.yaml#L13-L14)); until then `charts/system` "refuses to render a System
  whose name is on it" ([systems `retired.yaml:16-17`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/retired.yaml#L16-L17)).
- **Creates:** the organization, three teams, six public repositories with
  rulesets and CODEOWNERS that name your organization.
- **Worked if:** the plan test passed, and `gh api repos/<org>/<repo>/rulesets`
  lists `main-protection` on each repository (this page's command [I]).
- **Must be true:** two GitHub identities exist.
- **Expected red checks:** with no tenant file, `systems`' advisory check
  reports `tenants/ is missing` ([systems `scripts/check_tenants.py:86-89`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/scripts/check_tenants.py#L86-L89)), and
  `platform-config`'s chart check reads `tenants/svc-hello.yaml` from your
  `systems` repo ([platform-config `scripts/check_charts.py:486`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/scripts/check_charts.py#L486)), so it fails until
  step 11. It does not report that and carry on: the file is opened with no
  guard, so the script stops there with a Python `FileNotFoundError`, and the
  parts of the check that come after that line do not run on any push or
  pull request before step 11 [I]. `svc-hello`'s `claims` job is red too: it requires `claims.yaml`
  at the repository root, which you left out, and reads
  `tenants/svc-hello.yaml` from your `systems`
  ([svc-hello `.github/scripts/check_claims.py:71`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/scripts/check_claims.py#L71), [svc-hello `.github/scripts/check_claims.py:77`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/scripts/check_claims.py#L77)), so it fails
  until step 12; the workflow calls it advisory
  ([svc-hello `.github/workflows/validate.yml:19-22`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L19-L22)). None of the three checks is
  required by its ruleset (live read, 2026-11-30;
  [GITHUB-SETUP.md](GITHUB-SETUP.md#5-rulesets)) [I].

### Step 1. Local tools and Google credentials [I]

- **Do:** install the tools in the table above, then
  ```
  gcloud auth login
  gcloud auth application-default login
  ```
  ([`README.md:123-126`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L123-L126); the `gcloud auth login` line is the one
  `cycle.sh` asks for when credentials have expired, [`scripts/cycle.sh:215-221`](../scripts/cycle.sh#L215-L221)).
- **Where:** your laptop, in your clone of `platform-bootstrap`.
- **Worked if:** `gcloud auth list` shows the identity that holds the billing
  and project-creation rights, and
  `gcloud auth application-default print-access-token` prints a token and no
  error. The second is the login Terraform uses, and `gcloud auth list` does
  not show it (this page's commands [I]).
- **Note:** the reference build's Workspace organization expires both
  credentials overnight ([`scripts/cycle.sh:213-215`](../scripts/cycle.sh#L213-L215)); expect to repeat
  this at the start of each session.

### Step 2. Layer 0, genesis on local state, then move the state into its own bucket [I]

The recorded runbook for this is [`README.md:209-245`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L209-L245); layer 0 and layer 1
have been live in the reference project since 2026-08-06
([`README.md:1123-1127`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L1123-L1127)), but the current layer 0 (sixteen APIs, the
`config-connector` service account) has never been applied to an empty
project.

- **Where:** from the root of your `platform-bootstrap` clone.
- **Do:**
  ```
  cd layers/0-foundation
  cp terraform.tfvars.example terraform.tfvars
  # set billing_account; set project_id to your own (project ids are global);
  # leave gke_security_group commented out for now.
  # COMMENT OUT the backend "gcs" block in backend.tf (genesis only), then:
  terraform init
  terraform apply
  ```
  Expect this apply to end with one error, on the Workload Identity binding
  (see the warning below); carry on. Then restore the backend block and move
  the state, typing the bucket name yourself:
  ```
  terraform init -backend-config="bucket=<project_id>-tfstate" -migrate-state
  ```
  Answer `yes` ([`README.md:222-245`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L222-L245), [`layers/0-foundation/backend.tf:1-20`](../layers/0-foundation/backend.tf#L1-L20)). The bucket is
  named `<project_id>-tfstate` ([`layers/0-foundation/main.tf:8`](../layers/0-foundation/main.tf#L8), [`layers/0-foundation/main.tf:147-148`](../layers/0-foundation/main.tf#L147-L148)),
  and this is the form `backend.tf`'s own comment gives
  ([`layers/0-foundation/backend.tf:9`](../layers/0-foundation/backend.tf#L9)). The README's record at that place
  shows `-backend-config="bucket=$(terraform output -raw tfstate_bucket)"`
  ([`README.md:241`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L241)); once the backend block is restored, that inner
  `terraform output` stops with "Backend initialization required" and the
  bucket comes out empty, so do not use it [I].
- **Lock files:** the first `terraform init` here, and every later one in
  this repository and in `platform-roles`, adds one `h1:` hash per provider to
  the committed `.terraform.lock.hcl` when your platform's hash is not in it
  yet. Do not commit those lines, and leave them in place while you work in
  that directory. Discard them only when you need a clean tree, for example
  before a commit (this page's choice [I]):
  ```
  git -C <your platform-bootstrap clone> checkout -- layers/0-foundation/.terraform.lock.hcl layers/1-network/.terraform.lock.hcl layers/2-cluster/.terraform.lock.hcl layers/3-argocd/.terraform.lock.hcl
  git -C <your platform-roles clone> checkout -- terraform/.terraform.lock.hcl
  ```
  After discarding them, the next `terraform plan` or `apply` in that
  directory stops with an error saying the cached provider package "does not
  match any of the checksums recorded in the dependency lock file" (`plan`
  prints it under "Required plugins are not installed") until you run
  that directory's `terraform init` command again, as its step gives it,
  which adds the lines back (seen on 2026-12-01 with Terraform 1.9.8 on
  linux_arm64 and a one-provider stand-in configuration, not with these
  layers [I]).


- **Decide first:** where the project sits. **If your domain has an
  organization, put the project under it:** set `org_id` in
  `terraform.tfvars` to the numeric id that `gcloud organizations list`
  prints (this page's command and advice [I]). A Google Workspace or Cloud
  Identity domain has one: "Once you have created your Google Workspace or
  Cloud Identity account and associated it with a domain, your organization
  resource will be automatically created for you"
  ([Google Cloud, Creating and managing organization resources](https://cloud.google.com/resource-manager/docs/creating-managing-organization),
  read 2026-12-03). The same page says constraints are "automatically created
  and enforced on your organization when it is created"; whether any of them
  stops a step here on a new organization has not been tried [I]. The
  organization parent is the arrangement the reference project runs in, so it is the
  only one with a record: the README says the reference project "sits under
  a Google Workspace org" ([`README.md:899-905`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L899-L905)). The variable's own
  description says null "is the expected setup for this reference build"
  ([`layers/0-foundation/variables.tf:19-23`](../layers/0-foundation/variables.tf#L19-L23)); the two disagree, and the README
  describes what was built. Use `folder_id` in place of `org_id` only if
  your organization keeps projects in folders; they are mutually exclusive.
  Groups for GKE RBAC need a Workspace or Cloud Identity domain either way.
  Whether a project with no organization parent resolves group RBAC is not
  stated anywhere in the repositories and has not been tried [I].
- **Creates:** the project linked to billing; sixteen APIs
  ([`layers/0-foundation/main.tf:27-127`](../layers/0-foundation/main.tf#L27-L127)); the state bucket
  `<project_id>-tfstate`; five Artifact Registry remote repositories
  ([`layers/0-foundation/registry.tf`](../layers/0-foundation/registry.tf)); the node service account `gke-nodes`
  and its two roles; the engine's service account `config-connector` with one
  Workload Identity binding and no role ([`layers/0-foundation/iam.tf:107-124`](../layers/0-foundation/iam.tf#L107-L124)); on a new project
  that one binding is expected to fail until step 10a (warning below).
- **Worked if:** `terraform output tfstate_bucket` prints `<project_id>-tfstate`,
  `terraform output config_connector_service_account_email` prints
  `config-connector@<project_id>.iam.gserviceaccount.com` (step 6 reads it),
  and after the migration `terraform plan` shows one resource to add, the
  Workload Identity binding, and nothing else (this page's check [I]).
- **Must be true:** step 1. The local `terraform.tfstate` from genesis is
  gitignored; keep it until the migration has been confirmed (this page's
  advice [I]).

> **Warning: the Workload Identity binding fails on a project that has never
> had a cluster [I, not run].** Layer 0 binds `roles/iam.workloadIdentityUser`
> on `config-connector@` for
> `serviceAccount:<project_id>.svc.id.goog[cnrm-system/cnrm-controller-manager]`
> ([`layers/0-foundation/iam.tf:120-124`](../layers/0-foundation/iam.tf#L120-L124)). That pool does not exist yet. Google's
> page, read 2026-12-01: "When you enable Workload Identity Federation for GKE
> on a cluster, GKE does the following: Creates a fixed workload identity pool
> for the cluster's Google Cloud project with the following format:
> PROJECT_ID.svc.id.goog", and "GKE doesn't delete this workload identity pool
> even if you delete all of the clusters in your project"
> ([Workload Identity Federation for GKE](https://docs.cloud.google.com/kubernetes-engine/docs/concepts/workload-identity)).
> Your first cluster comes in step 10. Expect the apply to stop with one error
> on `google_service_account_iam_member.config_connector_workload_identity`;
> IAM is known to reject a binding that names a missing pool with "Identity
> Pool does not exist". The reference project never met this: its cluster
> existed before the binding was written. What to do:
> - Carry on. Terraform still creates every resource that does not depend on
>   the binding and saves them, with the outputs, in state. Nothing depends on
>   it: no output of layer 0 names it ([`layers/0-foundation/outputs.tf:1-59`](../layers/0-foundation/outputs.tf#L1-L59)), and the
>   only things that use it are Config Connector's pods, which first run in
>   step 10.
> - Expect the same single error again in step 5.
> - Apply layer 0 once more in step 10a, after the cluster exists and before
>   step 11. `scripts/cycle.sh` never applies layer 0
>   ([`scripts/cycle.sh:183-204`](../scripts/cycle.sh#L183-L204)), so nothing does it for you.

### Step 3. The Cloud Identity API: layer 0 enables it, nothing to do by hand [I]

- **Do:** nothing. Since 2026-12-01 step 2's apply enables
  `cloudidentity.googleapis.com` with the other APIs
  ([`layers/0-foundation/main.tf:116-125`](../layers/0-foundation/main.tf#L116-L125)). It is the project
  the `gcloud identity groups` calls of step 4 name as `--billing-project`.
- **Why the step is still here:** until that date layer 0 did not enable it,
  and this step was one command by hand, which is how the reference project
  got it on 2026-09-16
  ([`README.md:342-346`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L342-L346), [`README.md:348-358`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L348-L358)). The step keeps its number so
  that every other step keeps its own. No apply of the new line is recorded
  anywhere: on the reference project it is declared and not yet applied
  ([`README.md:1037-1041`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L1037-L1041)). So this step is [I].
- **Worked if:** `gcloud services list --enabled --project=<project_id>`
  includes `cloudidentity.googleapis.com` (this page's command [I]). If it
  does not, run the command the reference project ran [C]:
  ```
  gcloud services enable cloudidentity.googleapis.com --project=<project_id>
  ```
- **Must be true:** step 2 (the project exists and layer 0 is applied).

### Step 4. Google Groups: the umbrella group and the team group (4a and 4c [C]; 4b and 4d [I])

**4a. Create the groups and nest them [C].** Recorded as run on 2026-09-16
([`README.md:332-388`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L332-L388); [systems `README.md:337-356`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/README.md#L337-L356)). Group creation does not
touch the engine, so the record applies; what the current engine does with
the groups is step 11's question. For the target state you need the umbrella
group and one team group, `payments` (the team `svc-hello`'s tenant file
names, [systems `tenants/svc-hello.yaml:50`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-hello.yaml#L50)). The reference build also created
`checkout@`, for `svc-ledger`; you do not need it. One flag differs from the
record: the README's record at that place shows `--group-display-name`
([`README.md:367-378`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L367-L378)), and the current gcloud accepts `--display-name` (the
`gcloud identity groups create` reference page, read 2026-12-01, lists
`--display-name` and no `--group-display-name`), so the commands below use
`--display-name` [I].

```
gcloud identity groups create gke-security-groups@<domain> \
  --organization=<domain> --display-name="GKE security groups" \
  --labels=cloudidentity.googleapis.com/groups.discussion_forum \
  --billing-project=<project_id>
gcloud identity groups create payments@<domain> \
  --organization=<domain> --display-name="Payments" \
  --labels=cloudidentity.googleapis.com/groups.discussion_forum \
  --billing-project=<project_id>
gcloud identity groups memberships add \
  --group-email=gke-security-groups@<domain> \
  --member-email=payments@<domain> \
  --billing-project=<project_id>
```

Every `gcloud identity` call needs `--billing-project`; without it the
calls fail for a quota-project reason that has nothing to do with groups
([`README.md:348-352`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L348-L352)). The umbrella's local part must be exactly
`gke-security-groups` ([`layers/0-foundation/variables.tf:41-45`](../layers/0-foundation/variables.tf#L41-L45)); layer 0
refuses anything else ([`layers/0-foundation/variables.tf:58-70`](../layers/0-foundation/variables.tf#L58-L70)).

**4b. Remove the creator's direct membership of the umbrella group [I].**
Creating the umbrella makes its creator a direct `OWNER`/`MEMBER`, and GKE
wants groups only inside it. The reference build recorded this as to do, and
it was still in place at the end of that day ([`README.md:390-393`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L390-L393),
[systems `README.md:358-361`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/README.md#L358-L361)). No repository gives the command. In the Admin
console, or with this page's command [I, not run]:

```
gcloud identity groups memberships delete \
  --group-email=gke-security-groups@<domain> \
  --member-email=<creator-email> \
  --billing-project=<project_id>
```

`<creator-email>` is the Google identity that ran the 4a commands, the one
`gcloud config get-value account` prints in that shell. Both flags are the
required ones on the `gcloud identity groups memberships delete` reference
page (read 2026-12-01); `--billing-project` is needed as for every
`gcloud identity` call (above).

**4c. Set "View Members" for group members, on the umbrella and on the team
group [C].** In the Admin console. Without it GKE cannot read membership,
and the failure looks exactly like group RBAC being switched off
([`README.md:398-404`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L398-L404), [`layers/2-cluster/gke.tf:118-126`](../layers/2-cluster/gke.tf#L118-L126)).
Nothing in this step confirms 4c. The check below reads membership only, and
the README records the setting without a console path or a command. A missed
4c shows only when a person whose access comes through a group first uses
`kubectl` (step 4d's person, if you added one), and it looks like the other
fault [I].

**4d. Put a person in `payments@` if you will test team access [I].** Not a
project owner ([`README.md:393-396`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L393-L396)). Not needed for the target state.

- **Worked if:** `gcloud identity groups memberships list --group-email=gke-security-groups@<domain> --billing-project=<project_id>`
  shows `payments@<domain>` and no person (this page's command [I]).
- **Must be true:** steps 2 and 3; a Workspace or Cloud Identity admin.

> **Wait: group membership caching.** Membership changes take a few minutes
> to reach GKE, plus about an hour of credential caching on the cluster
> ([`layers/2-cluster/gke.tf:127-134`](../layers/2-cluster/gke.tf#L127-L134)). It does not block the next steps;
> it matters when you test RBAC.

### Step 5. Layer 0 again, with the group [I]

- **Where:** `layers/0-foundation`.
- **Do:** uncomment `gke_security_group = "gke-security-groups@<domain>"` in
  `terraform.tfvars`, then `terraform plan` and `terraform apply`
  ([`layers/0-foundation/terraform.tfvars.example:10-22`](../layers/0-foundation/terraform.tfvars.example#L10-L22), [`README.md:406-408`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L406-L408)).
- **Creates:** one binding, `roles/container.clusterViewer` for the umbrella
  group ([`layers/0-foundation/iam.tf:172-181`](../layers/0-foundation/iam.tf#L172-L181)). The M2 apply of this step
  added fourteen resources, most of them the retired Crossplane identity
  ([`README.md:406-416`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L406-L416)); on today's layer 0 it should be one [I].
- **Worked if:** the plan shows one resource to add, and the apply succeeds.
  On a new project, expect two to add instead: this binding and the Workload
  Identity binding still missing from step 2. The apply then creates the
  group binding and fails on the other with the same error as in step 2,
  which is expected until step 10a (step 2's warning) [I].
- **Must be true:** step 4a; the group must exist or the binding fails the
  apply ([`layers/0-foundation/iam.tf:168-171`](../layers/0-foundation/iam.tf#L168-L171)).
- **Why not in step 2:** the variable is null on purpose until the group
  exists. If you created the groups before step 2, you can set it in step 2
  and skip this step [I].

### Step 6. Apply `platform-roles`, the engine's permissions [I]

This Terraform root is not a numbered step in any other runbook. It reads
layer 0's state and turns the four files in `roles/` into custom roles, then
grants them and `roles/compute.viewer` to `config-connector@`
([platform-roles `README.md:5-7`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/README.md#L5-L7), [platform-roles `README.md:55-58`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/README.md#L55-L58)). Without it the engine has no role at all
([`layers/0-foundation/iam.tf:85-91`](../layers/0-foundation/iam.tf#L85-L91)), and the first tenant's registry,
service account and database would not be created [I].

- **Where:** from the root of your `platform-roles` clone.
- **Do:** set `project_id` (a variable with the reference default,
  [platform-roles `terraform/providers.tf:17-21`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/terraform/providers.tf#L17-L21)) in `terraform/terraform.tfvars`, a
  file you create (this repository has no example file, and its `.gitignore`
  ignores `terraform.tfvars`), then
  ```
  cd terraform
  terraform init -backend-config="bucket=<project_id>-tfstate"
  terraform plan
  terraform apply
  ```
  ([platform-roles `README.md:96-106`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/README.md#L96-L106)).
- **Creates:** four project custom roles and five grants to the engine
  ([platform-roles `terraform/roles.tf`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/terraform/roles.tf), [platform-roles `terraform/grants.tf`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/terraform/grants.tf)).
- **Worked if:** the plan shows nine resources to add and the apply succeeds
  [I: counted from the two files]; then the README's second read shows the
  five roles for the engine ([platform-roles `README.md:142-148`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/README.md#L142-L148)).
- **Must be true:** step 2 (layer 0's state holds
  `config_connector_service_account_email`). It does not depend on the groups.
- **Record:** Apply A (2026-10-16) and Apply B (2026-10-29) were run by hand
  on the existing reference project ([platform-roles `README.md:129-132`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/README.md#L129-L132)). Nobody has
  applied today's tree to a new project.
- **Approval:** CODEOWNERS names `security` ([platform-roles `.github/CODEOWNERS:1-5`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/.github/CODEOWNERS#L1-L5)), but
  the ruleset requires no approval (live read, 2026-11-30). The approval is
  declared, not enforced ([platform-roles `README.md:42-48`](https://github.com/platform-factory/platform-roles/blob/eb42cc19fe9c563a32762bb9e52fdcf3d89a132d/README.md#L42-L48)).

### Step 7. Layer 1, the network and the edge [I]

- **Where:** from the root of your `platform-bootstrap` clone.
- **Do:** create `layers/1-network/terraform.tfvars` with `project_id` and `edge_domain`
  (`edge_domain` is not in the example file; it is a variable with the
  default `ref.thecloudgeek.io`, [`layers/1-network/variables.tf:114-118`](../layers/1-network/variables.tf#L114-L118)).
  Optionally `network_name` ([`layers/1-network/variables.tf:7-11`](../layers/1-network/variables.tf#L7-L11)); if you
  change it, `platform-config`'s `network` value changes with it
  ([platform-config `environments/reference.yaml:45`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L45)). Then
  ```
  cd layers/1-network
  terraform init -backend-config="bucket=<project_id>-tfstate"
  terraform plan
  terraform apply
  ```
  ([`README.md:247-261`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L247-L261)). Layers 1 to 3 have no `backend.tf`: each one's
  `backend "gcs"` block, with its own prefix, is in its `versions.tf`
  ([`layers/1-network/versions.tf:21-23`](../layers/1-network/versions.tf#L21-L23), [`layers/2-cluster/versions.tf:17-19`](../layers/2-cluster/versions.tf#L17-L19), [`layers/3-argocd/versions.tf:33-35`](../layers/3-argocd/versions.tf#L33-L35)),
  and the bucket comes from `-backend-config`.
- **Order rule:** generate this plan only after step 5's apply. A plan made
  earlier reads `gke_security_group` as null, and the cluster is built with no
  group RBAC and no error ([`README.md:324-330`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L324-L330), [`layers/2-cluster/locals.tf:23-40`](../layers/2-cluster/locals.tf#L23-L40)).
- **Creates:** the VPC and subnet, firewall, Cloud NAT, the jump box (always
  created), Private Services Access at `10.60.0.0/16`, the public and private
  DNS zones with one wildcard record each, two reserved addresses, the
  proxy-only subnet, a DNS authorization, a Google-managed wildcard
  certificate and its map, the Cloud Armor policy `edge-external` and an
  alert policy. The README lists these by kind ([`README.md:53`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L53), [`README.md:1013-1021`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L1013-L1021)); the
  specifics are in the files: the jump box is "Always created"
  ([`layers/1-network/variables.tf:77-80`](../layers/1-network/variables.tf#L77-L80)), the Private Services Access range
  defaults to `10.60.0.0` and `/16` ([`layers/1-network/variables.tf:100-110`](../layers/1-network/variables.tf#L100-L110)), and the
  Cloud Armor policy is named `edge-external` ([`layers/1-network/edge_armor.tf:6`](../layers/1-network/edge_armor.tf#L6)).
- **Worked if:** the apply succeeds; `terraform output gke_security_group`
  prints your umbrella group; `terraform output edge_public_zone_name_servers`
  prints four name servers.
- **Must be true:** step 5.
- **Expected:** the certificate stays `PROVISIONING` until step 8 is done
  ([`layers/1-network/edge_certs.tf:14-16`](../layers/1-network/edge_certs.tf#L14-L16)).

### Step 8. Delegate the edge's zone from your parent DNS host [C]

- **Where:** from the root of your `platform-bootstrap` clone (the command
  below uses `-chdir`, so it works from there whatever the previous step
  left you in), and at your parent DNS host.
- **Do:** at your parent DNS host, add NS records for `edge_domain` with the
  four values of `terraform -chdir=layers/1-network output edge_public_zone_name_servers`
  ([`layers/1-network/outputs.tf:144-147`](../layers/1-network/outputs.tf#L144-L147)). The reference build's parent
  zone is at a third-party DNS host; the step is the same at any host [I].
- **Record:** done on the current engine in M3; four NS records were in place
  by 16:59Z on 2026-11-03 and the certificate was `ACTIVE` when read at 17:11Z
  ([platform-factory `docs/build-log/m3-approval-boundary.md:298-305`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L298-L305)). The delegation is a
  manual step, not in Terraform ([platform-factory `docs/build-log/m3-approval-boundary.md:105-108`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L105-L108)).
- **Worked if:** the name servers answer for the zone on a public resolver,
  for example `dig NS <edge_domain> @8.8.8.8` (this page's command [I]), and
  `gcloud certificate-manager certificates describe edge-ref-wildcard --location=global --project=<project_id>`
  shows `ACTIVE` (this page's command [I]).
- **Must be true:** step 7.

> **Wait: DNS delegation.** In M3 the NS records went in three days after the
> edge was ready, and about 12 hours of cluster ran with no test meanwhile
> ([platform-factory `docs/build-log/m3-approval-boundary.md:632-635`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L632-L635), [platform-factory `docs/TRY-IT.md:363-366`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/TRY-IT.md#L363-L366)).
> That was the time until the operator published the records, not DNS
> propagation: when they were added was not observed
> ([platform-factory `docs/build-log/m3-approval-boundary.md:298-300`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L298-L300)). Do this step as
> soon as step 7 prints the name servers, and keep the cluster down while you
> wait. Steps 9 and 10 do not need it; step 14 does.

> **Wait: certificate issue.** In M3 the authorization read `AUTHORIZED` at
> 17:04:01Z and the certificate was `ACTIVE` at 17:11Z, about twelve minutes
> after the records were seen ([platform-factory `docs/build-log/m3-approval-boundary.md:301-305`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L301-L305)).
> One observation; the publish time is unknown.

### Step 9. Tell layers 2 and 3 about your project and your `platform-config` [I]

- **Where:** `layers/2-cluster` and `layers/3-argocd`.
- **Do:** in `layers/2-cluster/terraform.tfvars`, set `project_id`, and
  optionally `cluster_name` (default `platform-factory-ref`,
  [`layers/2-cluster/variables.tf:7-11`](../layers/2-cluster/variables.tf#L7-L11)). In
  `layers/3-argocd/terraform.tfvars`, set `project_id` and
  `root_app_repo_url = "https://github.com/<org>/platform-config"`
  ([`layers/3-argocd/variables.tf:13-17`](../layers/3-argocd/variables.tf#L13-L17)).
- **Why a file, not a flag:** `cycle.sh` runs `terraform apply -input=false
  -auto-approve` with no `-var` ([`scripts/cycle.sh:298-310`](../scripts/cycle.sh#L298-L310)), so it reads
  only `terraform.tfvars`.
- **Must be true:** your `platform-config` is pushed with your values
  (step 0), and its `config-connector/configconnector.yaml` names
  `config-connector@<project_id>.iam.gserviceaccount.com`
  ([platform-config `config-connector/configconnector.yaml:32`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/config-connector/configconnector.yaml#L32)).

### Step 10. Build the cluster and Argo CD with `scripts/cycle.sh up`, with no tenant yet [I]

- **Where:** the root of `platform-bootstrap`.
- **Do:**
  ```
  PROJECT_ID=<project_id> SYSTEMS_REPO=<org>/systems ./scripts/cycle.sh up
  ```
  `PROJECT_ID` and `SYSTEMS_REPO` are the script's environment overrides
  ([`scripts/cycle.sh:104-166`](../scripts/cycle.sh#L104-L166), [`scripts/cycle.sh:173-181`](../scripts/cycle.sh#L173-L181)). Without
  `SYSTEMS_REPO`, `up` counts the reference organization's tenant files and
  waits for tenants you do not have. The manual alternative is
  `terraform init -backend-config="bucket=<project_id>-tfstate"` and
  `terraform apply` in `layers/2-cluster`, then in `layers/3-argocd`
  ([`README.md:266-292`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L266-L292)); their backend blocks are in each layer's `versions.tf`
  ([`layers/2-cluster/versions.tf:17-19`](../layers/2-cluster/versions.tf#L17-L19), [`layers/3-argocd/versions.tf:33-35`](../layers/3-argocd/versions.tf#L33-L35)).
- **Creates:** the regional cluster with private nodes, a DNS-only control
  plane, Workload Identity, group RBAC, Dataplane V2, the Gateway API and
  FQDN policy ([`layers/2-cluster/gke.tf`](../layers/2-cluster/gke.tf)); Argo CD from its Helm chart 10.2.2, and the root
  Application on your `platform-config` ([`layers/3-argocd/argocd.tf`](../layers/3-argocd/argocd.tf)).
  Argo CD then syncs, wave by wave, Config Connector, Kyverno, its policies,
  the `systems` ApplicationSet (which generates nothing yet), the Gateways,
  and the two route ApplicationSets ([platform-config `README.md:78-108`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L78-L108)).
- **Worked if:** `up` ends with a `verify` row that reads `N/N Applications
  Synced/Healthy` and a `durable` row that reads "no durable resources carry
  a 'system' label yet" ([`scripts/cycle.sh:806-807`](../scripts/cycle.sh#L806-L807), [`scripts/cycle.sh:514-518`](../scripts/cycle.sh#L514-L518)).
  With no tenant file yet, `up` first prints the warning "could not count
  the tenant files in `<org>/systems`; waiting for Applications only", and
  the `verify` row's note then reads "`N/N` Applications Synced/Healthy; 0
  tenant(s) have Applications; tenant file count unknown; …". Both are
  expected at this step and are not failures
  ([`scripts/cycle.sh:776-779`](../scripts/cycle.sh#L776-L779), [`scripts/cycle.sh:799-800`](../scripts/cycle.sh#L799-L800)) [I].
  Then `kubectl get gateways -n edge` shows `external` and `internal` (this
  page's command [I]).
- **Must be true:** steps 5, 6, 7 and 9.
- **Record:** on the current engine `up` ran as a rebuild onto existing
  layers 0 and 1 with tenants in place: cycle 7 took 1960 s
  ([`scripts/cycle-results.tsv:59-63`](../scripts/cycle-results.tsv#L59-L63), whose `0` column is the exit code), with 0 manual
  interventions by the M2b log ([platform-factory `docs/build-log/m2b-engine-swap.md:1008-1009`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L1008-L1009)); cycles 9 and 10 timed
  out at verify with 1 and 2 interventions
  ([platform-factory `docs/build-log/m3-approval-boundary.md:115-121`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L115-L121)). No `up` has run on a
  project with no tenant and no durable resource; see "Not known until
  someone runs it".
- **If the cluster create fails with a stock-out:** set `node_locations` in
  `layers/2-cluster/terraform.tfvars` to zones with capacity and run `up`
  again ([`layers/2-cluster/terraform.tfvars.example:13-18`](../layers/2-cluster/terraform.tfvars.example#L13-L18)). Stock-outs
  failed two cluster creates in M2b ([platform-factory `docs/build-log/m2b-engine-swap.md:1897-1906`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L1897-L1906)).
- **Your results file:** `up` appends to `scripts/cycle-results.tsv`, which
  in your copy still holds the reference build's 91 rows, so your first
  cycle number continues from theirs ([`scripts/cycle.sh:235-269`](../scripts/cycle.sh#L235-L269)). That
  file is also the adoption check's memory of names it has seen
  ([`scripts/cycle.sh:376-394`](../scripts/cycle.sh#L376-L394)); see step 15. After `up` the file has
  new rows and the working tree is dirty. Leave the rows uncommitted: `down`
  and `park` append more, and no step needs them pushed (this page's choice
  [I]).
- **`kubectl` credentials for steps 10 to 14:** `up` fetches them itself:
  its verify runs `gcloud container clusters get-credentials` for the
  cluster with `--dns-endpoint` and writes your kubeconfig
  ([`scripts/cycle.sh:759-771`](../scripts/cycle.sh#L759-L771)). A new shell on the same machine keeps
  them. On another machine, or after the kubeconfig is gone, run this page's
  command [I]:
  ```
  gcloud container clusters get-credentials <cluster_name> \
    --location=<region> --project=<project_id> --dns-endpoint
  ```
  `<cluster_name>` is `platform-factory-ref` unless you set `cluster_name`
  in step 9, and `<region>` is `us-central1` unless you changed it; the
  cluster is regional, so its location is the region
  ([`layers/2-cluster/outputs.tf:30-33`](../layers/2-cluster/outputs.tf#L30-L33)). If the Google credentials themselves have
  expired, repeat step 1 first.

### Step 10a. Layer 0 once more, now that the cluster exists [I, not run]

Step 2's warning: on a new project the Workload Identity binding for Config
Connector fails until a cluster with Workload Identity has created the pool
`<project_id>.svc.id.goog`. Step 10's layer 2 created it.

- **Where:** from the root of your `platform-bootstrap` clone.
- **Do:**
  ```
  cd layers/0-foundation
  terraform plan
  terraform apply
  ```
  The plan should show one resource to add,
  `google_service_account_iam_member.config_connector_workload_identity`
  ([`layers/0-foundation/iam.tf:120-124`](../layers/0-foundation/iam.tf#L120-L124)), and nothing else. If it reads "No changes",
  the binding was created in step 2 after all and there is nothing to do.
- **Worked if:** the apply reports one added; `terraform plan` then reads
  "No changes"; and
  `gcloud iam service-accounts get-iam-policy config-connector@<project_id>.iam.gserviceaccount.com --project=<project_id>`
  lists `roles/iam.workloadIdentityUser` for
  `serviceAccount:<project_id>.svc.id.goog[cnrm-system/cnrm-controller-manager]`
  (this page's commands [I]).
- **Must be true:** step 10 has created the cluster. Do this before step 11:
  the tenant's objects are the first that need Config Connector to act.
  The pool stays when `down` destroys the cluster (step 2's warning quotes
  Google on that), so this is needed once per project [I].
- **If `up` timed out at verify** with `config-connector` not Healthy: whether
  that Application reports Healthy before the binding exists is not known.
  Do this step (the cluster exists once layer 2 has applied), then check
  `kubectl get applications -n argocd` again [I].

### Step 10b. Set `podSecurityVersion` to your cluster's minor version [I, not run]

`platform-config` pins the Pod Security labels of every tenant namespace to
one Kubernetes minor version, read from the reference cluster
([platform-config `environments/reference.yaml:99-104`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L99-L104)). It is the one value that waits for
your cluster ([VALUES-TO-CHANGE.md](VALUES-TO-CHANGE.md#6-anything-else)).

- **Where:** the author's own clone of `<org>/platform-config`, as the
  author identity: a branch, then a pull request into `main`. The ruleset
  exists by now, so a direct push is refused.
- **First, the author's working copies** (this page's commands [I]). This is
  the author's first change, and no earlier step gave the author a clone:
  the clones of GITHUB-SETUP section 3 belong to the setup identity, and in
  them `origin` is the reference organization. As the author (`gh auth
  login`, or `gh auth switch` when both identities share one machine), clone
  the four repositories the author changes; in these, `origin` is your
  organization:
  ```
  for r in platform-config systems svc-hello edge-config; do gh repo clone <org>/$r; done
  cd platform-config
  ```
  Steps 11, 12 and 14 add back the three files the setup identity kept in
  `~/aside`. If the author works on another machine or account, copy those
  three files to it first; they hold no secret.
- **Do:** read the version, then change line 104 of
  `environments/reference.yaml` to it (this page's commands [I]):
  ```
  kubectl version        # "Server Version: v1.NN.P-gke...": keep v1.NN
  git switch -c pod-security-version
  # edit environments/reference.yaml: podSecurityVersion: v1.NN
  git commit -am "podSecurityVersion: v1.NN, read from the new cluster"
  git push -u origin pod-security-version
  gh pr create --repo <org>/platform-config --base main --fill
  gh pr merge --repo <org>/platform-config --merge pod-security-version
  ```
  The value must match `^v1\.[0-9]{1,2}$`
  ([platform-config `charts/system/values.schema.json:232-235`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/values.schema.json#L232-L235)). No approval is
  required; `platform-config`'s chart check is red on this pull request for
  the reason step 0 gives, and is advisory. Because that check stops early,
  nothing checks this change before step 11.
- **Worked if:** the pull request is merged and `main` holds your version.
  The labels show it once a tenant namespace exists: after step 11,
  `kubectl get namespace svc-hello -o jsonpath='{.metadata.labels.pod-security\.kubernetes\.io/enforce-version}'`
  prints `v1.NN` ([platform-config `charts/system/templates/namespace.yaml:32-37`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/charts/system/templates/namespace.yaml#L32-L37)).
- **Must be true:** step 10 (the cluster exists to be read). Do it before
  step 11, so the first tenant namespace gets the right labels from the start.

### Step 11. The tenant: one file in `systems` [I]

- **Where:** the author's clone of `<org>/systems` (step 10b), a branch, then a pull request into `main`.
- **Do:** add `tenants/svc-hello.yaml` (the file you kept aside in step 0)
  with `spec.owner.repo: <org>/svc-hello` ([systems `tenants/svc-hello.yaml:55`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-hello.yaml#L55))
  and `team: payments` ([systems `tenants/svc-hello.yaml:50`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-hello.yaml#L50)). Open the pull
  request. The ruleset requires a pull request and no approval; CODEOWNERS
  requests `platform` ([systems `.github/CODEOWNERS:1`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/.github/CODEOWNERS#L1)). Merge it.
- **Expected red check:** the `systems` check is red on this first tenant
  pull request, and the reason is not your file. On a pull request the
  workflow copies the base commit's tenant files with
  `git archive "$BASE_SHA" tenants | tar -x -C "$RUNNER_TEMP/base"`
  ([systems `.github/workflows/check.yml:43-52`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/.github/workflows/check.yml#L43-L52)); after step 0 the base commit has no
  `tenants/` directory, so that step fails before the checker runs. The check
  is advisory ([systems `.github/workflows/check.yml:7-8`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/.github/workflows/check.yml#L7-L8)): merge anyway. Once this pull
  request has merged, `main` has `tenants/`, so the copy step works on every
  later pull request and the check can go green from the second tenant pull
  request on [I: read from the workflow, not run]. The fix belongs in the
  `systems` workflow, not here.
- **Must be true:** the group `payments@<domain>` exists and is nested under
  the umbrella (step 4); `<org>/svc-hello` exists with `main` and `k8s/`
  ([systems `README.md:151-171`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/README.md#L151-L171)); step 10 is green; step 6 has been applied; steps
  10a and 10b are done.
- **Creates:** the `svc-hello-system` Application, which renders
  `charts/system` into 17 objects: the namespace, NetworkPolicies, quota, the
  team's RoleBinding, service accounts, the seed Job's Role and RoleBinding, a
  ConfigMap, the tenant's AppProject
  and its two Applications `svc-hello` and `svc-hello-claims`, and four
  Config Connector objects, among them the Google service account and the
  Artifact Registry repository `svc-hello` ([platform-config `README.md:110-149`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L110-L149)).
- **Worked if** (`kubectl` credentials: step 10): `kubectl get applications -n argocd` shows `svc-hello-system`,
  `svc-hello` and `svc-hello-claims`, and
  `kubectl get artifactregistryrepositories -n svc-hello` shows the
  repository Ready (this page's commands [I]). `svc-hello` will be
  Progressing or Degraded until steps 12 and 13: the image tag does not
  exist yet and the database is not there.
- **Record:** on the current engine, a scratch tenant was onboarded from one
  file on 2026-10-29: the instance create began 12 s after the merge and the
  GRANT Job completed 12m28s after it ([platform-factory `docs/build-log/m2b-engine-swap.md:1048-1057`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L1048-L1057)),
  with two manual interventions caused by reusing another tenant's repo
  ([platform-factory `docs/build-log/m2b-engine-swap.md:1059-1069`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L1059-L1069)). `svc-onboard` went from
  merge to a running workload in under two minutes on 2026-10-19
  ([systems `README.md:186-192`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/README.md#L186-L192)). Neither was `svc-hello` on a new project.

### Step 12. The claims file: one file in `svc-hello` [I]

- **Where:** the author's clone of `<org>/svc-hello` (step 10b), a branch, then a pull request into `main`.
- **Do:** add `claims.yaml` (kept aside in step 0) unchanged; it asks for one
  database, `main`, Postgres 16, size S ([svc-hello `claims.yaml:29-39`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/claims.yaml#L29-L39)). Open the
  pull request; the required check is `go-test` (live read, 2026-11-30). The
  `claims` job renders the file against your `platform-config` and reads
  `tenants/svc-hello.yaml` from your `systems` ([svc-hello `.github/workflows/validate.yml:296-333`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/.github/workflows/validate.yml#L296-L333)),
  so open it after step 11 has merged. Merge it.
- **Creates:** through the `svc-hello-claims` Application, ten objects: a
  `SQLInstance` `svc-hello-main`, a `SQLDatabase` `app`, a `SQLUser` for the
  System's service account, four `IAMPolicyMember`s, a ConfigMap, a seed Job
  and a GRANT Job ([platform-config `README.md:159-198`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L159-L198)).
- **Worked if:** `kubectl get sqlinstances -n svc-hello` shows
  `svc-hello-main` Ready and the GRANT Job completes (this page's commands
  [I]); no `gcloud sql users create` was needed (see "Not known until
  someone runs it").
- **Must be true:** step 11 merged; step 7 (Private Services Access).

> **Wait: Cloud SQL create.** About eleven minutes for the scratch tenant's
> instance, 12m28s to the GRANT Job ([platform-factory `docs/build-log/m2b-engine-swap.md:1048-1057`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L1048-L1057));
> 13m59s for a second database on `svc-hello` ([platform-factory `docs/build-log/m2b-engine-swap.md:390-398`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L390-L398)).

### Step 13. Build and push the image by hand, then pin it [I]

No workflow builds or pushes images ([svc-hello `Makefile:1-9`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L1-L9),
[svc-hello `README.md:206-227`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/README.md#L206-L227)).

- **Where:** your `svc-hello` clone, on a laptop with Docker `buildx`, on
  `main` with step 12's merge pulled, so that the tag names a commit on
  `main` (this page's choice [I]; the build tag and `make set-image` agree on
  whichever commit is checked out).
- **Do:** once the registry from step 11 is Ready:
  ```
  git switch main && git pull
  make login PROJECT=<project_id>
  docker buildx build --platform linux/amd64 \
    -t us-central1-docker.pkg.dev/<project_id>/svc-hello/svc-hello:$(git rev-parse --short HEAD) \
    --push .
  make set-image PROJECT=<project_id>
  ```
  ([svc-hello `README.md:213-227`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/README.md#L213-L227); `PROJECT` is the Makefile's overridable variable,
  [svc-hello `Makefile:23-27`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L23-L27)). `make set-image` only matches an image line that
  already names your registry path ([svc-hello `Makefile:74`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/Makefile#L74)), so the image line
  must already have been edited to your project in step 0
  ([svc-hello `k8s/deployment.yaml:204`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/k8s/deployment.yaml#L204)).
- **Then:** commit `k8s/deployment.yaml` on a branch and open a pull request.
  The READMEs say `git push` to `main` ([svc-hello `README.md:224-227`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/README.md#L224-L227),
  [`README.md:456`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L456)), but the `main-protection` ruleset requires a pull
  request for every change to `main` (live read, 2026-11-30), so a direct
  push is refused [I]. Merge it; Argo CD syncs `k8s/` from `main`.
- **Who may push:** the person pushing needs write access to the System's
  registry. The chart grants `roles/artifactregistry.writer` on it to the
  team's group ([platform-config `README.md:136-143`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L136-L143)); a project owner can push anyway [I].
- **Worked if:** `kubectl get pods -n svc-hello` shows the pod Running and
  Ready (readiness waits for the database, [svc-hello `README.md:190-204`](https://github.com/platform-factory/svc-hello/blob/8e8491c925c14d05628e42fbc2392555afd9d53e/README.md#L190-L204)), and the
  `svc-hello` Application is Healthy.
- **Must be true:** step 11 (the registry), step 12 for readiness.

### Step 14. The route: one file in `edge-config`, approved by `security` [I]

- **Where:** the author's clone of `<org>/edge-config` (step 10b), a branch, then a pull request into
  `main`, opened by the author identity.
- **Do:** add `external/svc-hello/hello-internal.yaml` (kept aside in step 0;
  `host: hello-internal`, `service: svc-hello`, `port: 80`,
  [edge-config `external/svc-hello/hello-internal.yaml:15-17`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/external/svc-hello/hello-internal.yaml#L15-L17)). Its name and comments
  date from before it was moved to `external/` ([edge-config `README.md:45-48`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L45-L48)); you
  may use any route file name and host that pass the check
  ([edge-config `README.md:51`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L51) for the host grammar, [edge-config `README.md:105-110`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/README.md#L105-L110) for the file path and name). The required check `route files` reads your
  `systems` repo for the System name ([edge-config `.github/workflows/check.yml:41-56`](https://github.com/platform-factory/edge-config/blob/dcc272a8ea37111515a57424eb70b3c0ddac6744/.github/workflows/check.yml#L41-L56)),
  so step 11 must be merged.
- **Approval:** the ruleset asks for one approval from `security` on
  `external/**` ([.github `rulesets/edge-config/20261111T215153Z-10-after-workflow-reviewers.json:1`](https://github.com/platform-factory/.github/blob/3b00f5fd6416984252a7218c95c214834d2bf940/rulesets/edge-config/20261111T215153Z-10-after-workflow-reviewers.json#L1)).
  The approver identity, a member of `security`, approves; the author merges.
  Nobody lifts the rule.
- **Creates:** the Application `edge-external-svc-hello-hello-internal`,
  which renders an `HTTPRoute` on Gateway `external` with hostname
  `hello-internal.<edge_domain>`, and a `GCPBackendPolicy` naming the Cloud
  Armor policy `edge-external` ([platform-config `README.md:200-226`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/README.md#L200-L226)).
- **Worked if:** from anywhere,
  ```
  curl -s -o /dev/null -w '%{http_code}\n' https://hello-internal.<edge_domain>/notes
  ```
  prints `200` (this page's command [I]). `/notes` reads the database
  ([platform-factory `docs/build-log/m3-approval-boundary.md:313-316`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L313-L316)).
- **Must be true:** steps 8 (certificate `ACTIVE`), 11, 12, 13.
- **Record:** on the current engine, the one external route served 569 s
  after its merge, 404 until then ([platform-factory `docs/build-log/m3-approval-boundary.md:306-316`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L306-L316)).
  It merged with the rule lifted for ten seconds, because its author was the
  only member of `security` ([platform-factory `docs/build-log/m3-approval-boundary.md:134-136`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L134-L136), [platform-factory `docs/build-log/m3-approval-boundary.md:151-155`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L151-L155)).
  No route under `external/` has ever merged through the rule.

> **Wait: route propagation.** About 2.5 minutes for the ApplicationSet's git
> poll, then several minutes for the load balancer: 569 s from merge to 200
> in M3 ([platform-factory `docs/build-log/m3-approval-boundary.md:306-316`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L306-L316)).

This is the target state.

### Step 15. Cost control: `down`, then `park` [C]

- **Do:**
  ```
  PROJECT_ID=<project_id> SYSTEMS_REPO=<org>/systems ./scripts/cycle.sh down
  PROJECT_ID=<project_id> SYSTEMS_REPO=<org>/systems ./scripts/cycle.sh park
  ```
  ([`README.md:627-644`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L627-L644), [`README.md:531-535`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L531-L535)).
- **Creates or removes:** `down` drains what the Gateways made, then destroys
  layers 3 and 2; layers 0 and 1, the database and the registry stay
  ([`scripts/cycle.sh:928-938`](../scripts/cycle.sh#L928-L938), [`README.md:754-761`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L754-L761)). `park` sets
  `activationPolicy: NEVER` on every Cloud SQL instance labelled `system`
  ([`README.md:818-826`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L818-L826)).
- **Record:** cycle 11, on the current engine: `down` 876 s with the scripted
  edge drain, `park` stopped two instances
  ([`scripts/cycle-results.tsv:86-92`](../scripts/cycle-results.tsv#L86-L92), whose `0` column is the exit code), with 0
  interventions by the M3 log ([platform-factory `docs/build-log/m3-approval-boundary.md:121-122`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m3-approval-boundary.md#L121-L122)).
- **Do not** merge a team move or a System removal while the cluster is down
  ([`README.md:616-625`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L616-L625)).
- **Next `up`:** add `EXPECT_FRESH=1` only if you deleted a durable resource
  on purpose ([`README.md:784-790`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L784-L790)). If your copy of
  `scripts/cycle-results.tsv` still holds the reference build's rows, the
  names `cloudsql/svc-hello-main` and `registry/svc-hello` are already in it
  ([`scripts/cycle-results.tsv:41`](../scripts/cycle-results.tsv#L41)); an `up` during which your instance is
  first created would mark it `recreated` and the `durable` row red, though
  the run still exits 0 ([`scripts/cycle.sh:376-394`](../scripts/cycle.sh#L376-L394), [`scripts/cycle.sh:425-431`](../scripts/cycle.sh#L425-L431))
  [I]. In this page's order the instance is created between `up`s, so the
  next `up` should read it as `adopted` [I].

## What the target state does not need

- **The VPN.** `enable_vpn` defaults to false and was never built
  ([`layers/1-network/variables.tf:37-41`](../layers/1-network/variables.tf#L37-L41), [`README.md:42-44`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L42-L44)); nothing in
  the path reads it [I].
- **The Tailscale tailnet.** The jump box is always created by layer 1
  ([`layers/1-network/variables.tf:77-81`](../layers/1-network/variables.tf#L77-L81)), but joining it to a tailnet is a
  separate manual step ([`README.md:180-197`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L180-L197)) that only gives a laptop
  routes to private addresses. `kubectl` and Terraform reach the cluster by
  its DNS endpoint ([`README.md:152-160`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L152-L160)), `cycle.sh` does the same
  ([`scripts/cycle.sh:765-773`](../scripts/cycle.sh#L765-L773)), and the target state is reached from the
  public internet. So the target state needs neither the join nor the route
  approval of README step 5G ([`README.md:514-529`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L514-L529)) [I]. The jump box's
  break-glass IAP path needs `roles/iap.tunnelResourceAccessor`
  ([`README.md:176`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L176)), also not needed here.
- **The by-hand database user** of README step 5F
  ([`README.md:493-512`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L493-L512)). That was the Crossplane provider's defect; Config
  Connector created the user for a scratch tenant and for a second database
  on `svc-hello` ([platform-factory `docs/build-log/m2b-engine-swap.md:390-398`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L390-L398)). For
  `svc-hello`'s own first database on a new project it is not recorded; see
  below.

## Not known until someone runs it

- **Whether layer 0's first apply runs on application-default credentials
  that have no quota project.** Step 1 logs in on a machine that has no
  project of yours yet, and layer 0's provider block sets only the project
  and the region ([`layers/0-foundation/providers.tf:1-4`](../layers/0-foundation/providers.tf#L1-L4)). Google's
  "Troubleshoot your ADC setup" page (read 2026-12-01) says that with user
  credentials "you must specify the project to use for billing and quota"
  and gives `gcloud auth application-default set-quota-project YOUR_PROJECT`
  ([docs.cloud.google.com, troubleshoot ADC](https://docs.cloud.google.com/docs/authentication/troubleshoot-adc)). Before step 2 there is no project
  of yours to name. Whether step 2 fails for that reason has not been
  observed either way.
- **Whether the Workspace groups must exist before the first tenant.**
  Layer 0's grant to the umbrella group carries the comment "UNVERIFIED, and
  load-bearing": it rests on an IAM binding on a group resolving members of
  nested groups, which no single Google sentence states
  ([`layers/0-foundation/iam.tf:155-166`](../layers/0-foundation/iam.tf#L155-L166)). The `systems` README calls
  "groups first" "still the instruction rather than a measured consequence"
  ([systems `README.md:158-161`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/README.md#L158-L161)), and the tenant file says what GCP does with a
  group that does not exist is unverified ([systems `tenants/svc-hello.yaml:15-20`](https://github.com/platform-factory/systems/blob/87e9d412ddf80393563e25c8717643c1401b6bfd/tenants/svc-hello.yaml#L15-L20)).
  This page puts the groups first (step 4) because that is the instruction.
  What happens to the registry writer grant and the Cloud SQL grants if the
  group is missing has never been observed.
- **Whether the by-hand database IAM user is gone for `svc-hello` under
  Config Connector.** The README says so for one scratch tenant
  ([`README.md:509-512`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L509-L512)); the M2b log also shows the engine creating the
  user for `svc-hello`'s second database ([platform-factory `docs/build-log/m2b-engine-swap.md:390-398`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L390-L398)).
  `svc-hello`'s own `main` database was adopted, with its user, from M2
  ([platform-factory `docs/build-log/m2b-engine-swap.md:578-582`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L578-L582)), so its first creation on
  Config Connector has not happened. If the app logs
  `password authentication failed for user "svc-hello@<project_id>.iam"`,
  the user is missing ([`README.md:507-508`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L507-L508)).
- **Whether the image push must happen inside a verify window.** In M2 it
  did: the first bring-up onboarded the tenant during `up`, and the push was
  made while verify waited ([`README.md:468-483`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L468-L483)). In this page's order the
  tenant arrives after `up` has finished (steps 10 then 11), so no verify
  window is open during the push [I]. If you onboard the tenant before the
  first `up`, expect the M2 shape: push once the registry is Ready, and
  kubelet's retry recovers the pod, inside `SYNC_TIMEOUT_SECONDS` (2400 s)
  [I]. On the current engine, no image push is recorded at all.
- **How `scripts/cycle.sh` behaves on a project with no durable resources.**
  By reading: with no tenant file the contents API answers 404 (`tenants/`
  does not exist), `count_tenant_files` prints nothing and `up` waits for
  Applications only ([`scripts/cycle.sh:684-690`](../scripts/cycle.sh#L684-L690), [`scripts/cycle.sh:776-782`](../scripts/cycle.sh#L776-L782));
  the adoption check records "no durable resources carry a 'system' label
  yet" with exit code 0 ([`scripts/cycle.sh:514-518`](../scripts/cycle.sh#L514-L518)); `down`'s edge drain
  takes the first cluster in the project ([`scripts/cycle.sh:886-887`](../scripts/cycle.sh#L886-L887)) and waits until no
  `gkegw1-`/`k8s1-` forwarding rule or NEG is left ([`scripts/cycle.sh:846-847`](../scripts/cycle.sh#L846-L847),
  [`scripts/cycle.sh:863-868`](../scripts/cycle.sh#L863-L868), [`scripts/cycle.sh:912-924`](../scripts/cycle.sh#L912-L924)). Whether the
  `edge` Application reports Healthy with Gateways that carry no route, and
  how long the first cold pulls through new Artifact Registry remotes take,
  has not been observed [I]. Cycles 1 to 3 (M1) ran with no durable
  resources, on a different platform ([`README.md:745-746`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L745-L746), [`README.md:1137-1144`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L1137-L1144)).
- **Quota and stock-outs in a new billing account.** Two cluster creates
  failed with "does not have enough resources available" in M2b
  ([platform-factory `docs/build-log/m2b-engine-swap.md:1897-1906`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2b-engine-swap.md#L1897-L1906)). The M2 log says billing
  accounts carry a project-creation quota, "confirm before the test", and
  that was never verified ([platform-factory `docs/build-log/m2-paved-road.md:304-305`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/build-log/m2-paved-road.md#L304-L305)). Not
  known: whether a new account's default quotas (regional CPUs for three
  `e2-standard-4` nodes and up to six under autoscaling,
  [`layers/2-cluster/variables.tf:19-40`](../layers/2-cluster/variables.tf#L19-L40); global and regional addresses;
  Cloud SQL) cover this build, and whether a Free Trial account allows it.
- **Total time and total cost.** No stand-up from an empty account has been
  timed ([platform-factory `docs/TRY-IT.md:368-370`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/TRY-IT.md#L368-L370), [platform-factory `docs/FAQ.md:23-29`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/FAQ.md#L23-L29)). The measured
  times are rebuilds onto existing layers ([platform-factory `docs/TRY-IT.md:374-377`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/TRY-IT.md#L374-L377)). No
  measured spend exists for the current configuration (Config Connector, the
  Gateway, Cloud Armor) ([platform-factory `docs/TRY-IT.md:384-390`](https://github.com/platform-factory/platform-factory/blob/4c3e6d1ca49874878c65a5722434304dc585608a/docs/TRY-IT.md#L384-L390)); the README's hourly
  and monthly figures are list-price arithmetic written before M3 and leave
  out the load balancers, Cloud Armor, DNS, the certificate and Cloud SQL
  ([`README.md:64-68`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L64-L68), [`README.md:587-593`](https://github.com/platform-factory/platform-bootstrap/blob/cad97cbb4cef1d9cf2a79f76335a4c18cdfae8be/README.md#L587-L593)). The DNS wait (step 8) can
  dominate the elapsed time.
- **Whether `networkservices.googleapis.com` is needed** for the first
  Gateway. Layer 0 left it out on purpose and says to add it if the first
  Gateway fails naming it ([`layers/0-foundation/main.tf:103-112`](../layers/0-foundation/main.tf#L103-L112)). The M3
  Gateways came up without it on the reference project, which may have had
  other APIs on; on a new project it is [I].
- **Whether a project with no organization parent is enough for group RBAC.**
  Step 2 advises the organization parent, which is what the reference project
  has, so following this page does not answer it.
- **Whether `podSecurityVersion: v1.36` matches your cluster.** It was read
  from the reference cluster on 2026-10-31 and is to be set to the cluster's
  minor version after a rebuild ([platform-config `environments/reference.yaml:99-104`](https://github.com/platform-factory/platform-config/blob/0124fd28cd83148c30f1f127ae89a297dcee6220/environments/reference.yaml#L99-L104)).
  GKE's REGULAR channel will have moved; until you change it, the namespace
  labels pin an older Pod Security version [I]. Step 10b changes it.
- **Whether layer 0's Workload Identity binding fails on a new project, and
  how.** Step 2's warning expects one error on that binding until the first
  cluster has created the pool `<project_id>.svc.id.goog`, and step 10a
  applies layer 0 again. Nobody has applied layer 0 to a project that never
  had a cluster, so the error text, and whether anything else in the step 2
  apply is affected, have not been observed [I].
- **Whether the plan question is real** ([GITHUB-SETUP.md](GITHUB-SETUP.md#open-item-does-your-plan-allow-the-path-scoped-team-review)).

## Differences from the order drafted in the 2026-11-29 review

- Step 0 now leaves the tenant, claims and route files and `svc-ledger.yaml`
  out of the first push, so the target state's three files arrive by pull
  request and no retired-name rule is triggered.
- The cluster is built (step 10) before the tenant (step 11), with
  `PROJECT_ID` and `SYSTEMS_REPO` set, and `root_app_repo_url` goes in
  `terraform.tfvars` because `cycle.sh` passes no variables.
- The claims file is its own step (12), after the tenant, because its check
  reads the tenant file.
- The image pin is a pull request, not a push to `main`.
- The DNS delegation is started as soon as layer 1 prints the name servers;
  only the route (step 14) waits for it.
- `platform-roles` (step 6) depends only on layer 0; it is placed after the
  group apply to keep layer-0 work together.
