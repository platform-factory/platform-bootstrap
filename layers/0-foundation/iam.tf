# A dedicated least-privilege node service account instead of the default
# Compute Engine service account. Two independent problems converge on the
# same fix:
#   - Private nodes (2-cluster) pulling from the ADR-0010 Artifact Registry
#     remote repos need artifactregistry.reader; the default SA doesn't
#     have it.
#   - This project is created under a Google Workspace org (var.org_id).
#     Orgs created on or after 2024-05-03 enforce the
#     iam.automaticIamGrantsForDefaultServiceAccounts organization policy
#     constraint by default, which stops the default Compute Engine SA from
#     automatically getting any project role at all — so on this org, that
#     SA can have NO permissions, and nodes fail logging, monitoring, and
#     image pulls on first boot regardless of the Artifact Registry
#     question above.
#
# Lives in foundation, not 2-cluster: identity persists, compute is
# disposable — the same boundary rule as everything else in this repo —
# and it avoids recreating (and re-propagating IAM for) the service
# account on every teardown/rebuild cycle.
#
# Role list verified 2026-08-06 against Google's current GKE
# node-service-account guidance:
#   - docs.cloud.google.com/kubernetes-engine/security/configure-node-service-accounts
#   - docs.cloud.google.com/kubernetes-engine/docs/how-to/hardening-your-cluster
# This corrects an older, still widely-repeated pattern of granting four
# separate roles (logging.logWriter, monitoring.metricWriter,
# monitoring.viewer, stackdriver.resourceMetadata.writer). Google's CURRENT
# official Terraform example for this exact task grants exactly one
# consolidated predefined role instead:
#
#   resource "google_service_account" "default" { ... }
#   resource "google_project_iam_member" "default" {
#     role   = "roles/container.defaultNodeServiceAccount"
#     member = "serviceAccount:${google_service_account.default.email}"
#   }
#
# That same doc page's Config Connector tab (a different tool, shown as an
# alternative to the Terraform tab above, not an addition to it) grants the
# equivalent access as four roles — logging.logWriter, monitoring.metricWriter,
# monitoring.viewer, autoscaling.metricsWriter — confirming
# defaultNodeServiceAccount already bundles those four, autoscaling metrics
# included (this cluster runs the node-count autoscaler, so that coverage
# matters). Note the fourth role there is autoscaling.metricsWriter, not
# stackdriver.resourceMetadata.writer — that role does not appear anywhere
# in either current doc page and was not carried forward here.
resource "google_service_account" "gke_nodes" {
  project      = google_project.this.project_id
  account_id   = "gke-nodes"
  display_name = "GKE node identity (2-cluster) — deliberately not the default Compute Engine service account"
}

resource "google_project_iam_member" "gke_nodes_default" {
  project = google_project.this.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

# ADR-0010: lets nodes pull from the remote-repo image caches in
# registry.tf. Google's own docs grant this role per-repository rather
# than project-wide (tighter scope); this binds it at the project instead
# — five separate per-repository bindings for five remotes was judged more
# indirection than this reference build's blast radius justifies, though
# per-repository is the more correct production pattern if this SA ever
# needs to NOT read one of the five.
#
# Both bindings on this page are additive (google_project_iam_member),
# never authoritative (google_project_iam_policy / google_project_iam_binding)
# — those replace the entire project policy for the role, which would
# clobber the org's own bindings and GKE's own service-agent bindings on
# this project, not just add to them.
resource "google_project_iam_member" "gke_nodes_artifact_registry" {
  project = google_project.this.project_id
  role    = "roles/artifactregistry.reader"
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

# ---------------------------------------------------------------------------
# M2b: the Config Connector engine's identity (ADR-0017 §1, ADR-0018).
# ---------------------------------------------------------------------------
#
# The new engine runs under one Google service account, as Crossplane's did:
# Config Connector in cluster mode names it in its ConfigConnector object
# (platform-config/config-connector/configconnector.yaml).
#
# ONLY THE IDENTITY LIVES HERE. Its permissions do not: they are the files and
# grants in the platform-roles repo, approved by security and applied by a
# person (ADR-0018 §1). Layer 0 says "this identity exists"; platform-roles
# says "this is everything it may do". So there is no role binding for this
# account on this page, and none may be added here: one stray grant would sit
# outside the list security reviews.
#
# ADDITIVE, like every M2b change in this repo (ADR-0017 §1). The Crossplane
# identity that stood above this block, its grants, its bindings and
# Crossplane core's registry-reader grant had to stay until the engine swap's
# rollback leg had run (2026-10-27), because this repo is not selected by
# branch and a Crossplane rebuild had to keep working. They left this file in
# #36 (issue #27) and left the project with the layer-0 apply of 2026-11-29.
# Since that apply, a Crossplane rebuild needs them restored first
# (ADR-0017 §12): the twelve resources, the local and the output that #36
# removed, from this file and outputs.tf as at its parent commit, then a
# layer-0 apply; the account then comes back as a new identity under the same
# email.
#
# The name matters twice. `config-connector` is 16 characters, inside the
# 6-30 GCP allows. And a System of the same name would adopt this account by
# name, so charts/system in platform-config refuses it as a System name.
resource "google_service_account" "config_connector" {
  project    = google_project.this.project_id
  account_id = "config-connector"

  # Bytes, not characters: § is 2. Well under the 100-byte limit.
  display_name = "Config Connector engine identity (ADR-0017 §1)"
}

# The Workload Identity binding: Config Connector's controller, in cluster
# mode, runs as the Kubernetes service account cnrm-controller-manager in
# cnrm-system, and this is the only binding its install needs [C, Config
# Connector manual-install doc, cited in ADR-0017 §1]. The operator creates
# that Kubernetes service account and its annotation; this is the IAM half.
resource "google_service_account_iam_member" "config_connector_workload_identity" {
  service_account_id = google_service_account.config_connector.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${google_project.this.project_id}.svc.id.goog[cnrm-system/cnrm-controller-manager]"
}

# ---------------------------------------------------------------------------
# M2: the one cloud IAM grant that tenancy needs (ADR-0012 §5).
# ---------------------------------------------------------------------------
#
# GKE will not even let a human AUTHENTICATE to a cluster without
# container.clusters.get at the project — RBAC is only consulted after that
# hop succeeds. So every team member needs a project-level binding before any
# RoleBinding the platform's System recipe writes can matter (since M2b
# platform-config's `system` chart; in M2 the System Composition).
#
# This grants it ONCE, to the umbrella group, instead of per team from that
# recipe. Two consequences, and both are the point of ADR-0012 §5:
# moving a service between teams touches no cloud IAM at all (which is what
# lets C-06 honestly report "one file touched"), and the engine never
# needs project-IAM-admin power for tenancy — only for the two Cloud SQL
# roles, under a condition that allows exactly those two. Since M2b that
# grant is platform-roles' engine_project_iam.
#
# roles/container.clusterViewer confirmed 2026-09-16 against
# docs.cloud.google.com/iam/docs/roles-permissions/container. Exactly five
# permissions: container.clusters.connect, container.clusters.get,
# container.clusters.list, resourcemanager.projects.get,
# resourcemanager.projects.list. Note .connect as well as .get — that is what
# `gcloud container clusters get-credentials` needs, and with 2-cluster's
# DNS-endpoint-only, identity-gated control plane it is the whole "day one
# access" story for a team member: this grant gets them a kubeconfig, and
# in-cluster RBAC decides what they can see with it. The group sees NOTHING
# in the cluster until a RoleBinding says otherwise.
#
# UNVERIFIED, and load-bearing: that an IAM binding on `group:` resolves
# members of NESTED groups (the team groups live inside the umbrella group —
# GKE's setup doc requires the nesting and forbids adding individual users to
# gke-security-groups). No single Google sentence states it outright. What is
# documented: each member of a group inherits roles granted to that group, and
# a nested group is a member; Policy Analyzer expands nested groups when
# answering who-has-permission; GKE's own RBAC path explicitly resolves
# nesting and counts nested memberships toward its 2000-group limit. ADR-0012
# §5 records the fallback if it turns out not to hold: the grant moves to a
# per-team ProjectIAMMember in the Composition, and C-06's "re-created" column
# gets an entry. Confirm on the first real login before writing it down as
# settled.
#
# Guarded on the variable because the Google Group may not exist yet —
# creating it is a Workspace-admin task outside Terraform, and a binding to a
# non-existent group fails the apply. Null (the default) creates nothing, so
# the floor apply can land before the groups do.
resource "google_project_iam_member" "gke_security_groups_cluster_viewer" {
  count = var.gke_security_group == null ? 0 : 1

  project = google_project.this.project_id
  role    = "roles/container.clusterViewer"

  # The "group:" prefix is required by the API (and by Terraform); only the
  # Console lets you omit it. iam/docs/principal-identifiers, 2026-09-16.
  member = "group:${var.gke_security_group}"
}
