# Derived exactly once here; layers 1 and 2 recompute the same formula from
# the same var.project_id to find this bucket via terraform_remote_state
# (they're independent state files — there's no way to share a local across
# a state boundary without a module, and a module wrapping one string isn't
# worth the indirection). If this formula ever changes, it has to change in
# all three layers' locals.tf.
locals {
  tfstate_bucket = "${var.project_id}-tfstate"
}

resource "google_project" "this" {
  project_id      = var.project_id
  name            = var.project_display_name
  billing_account = var.billing_account
  org_id          = var.org_id
  folder_id       = var.folder_id

  # Provider default is "PREVENT" (blocks terraform destroy from deleting the
  # project). This is a throwaway reference-build project meant to be torn
  # down and rebuilt across sessions (see README "teardown" section), so we
  # opt out of that safety rail deliberately.
  deletion_policy = "DELETE"
}

# Exactly the APIs this repo's layers need. Nothing for Argo CD itself
# (3-argocd talks to the cluster's Kubernetes API, not a GCP API).
locals {
  services = [
    "compute.googleapis.com",              # VPC, subnets, firewall rules, VPN, NAT (1-network, 2-cluster)
    "container.googleapis.com",            # GKE (2-cluster)
    "iam.googleapis.com",                  # workload identity bindings (2-cluster)
    "iamcredentials.googleapis.com",       # short-lived tokens for workload identity / gcloud auth
    "cloudresourcemanager.googleapis.com", # project-level IAM used by the above
    "serviceusage.googleapis.com",         # lets Terraform itself manage enabled services
    "storage.googleapis.com",              # the state bucket below, and GCS generally
    "artifactregistry.googleapis.com",     # the remote-repo image plane below (registry.tf) — ADR-0010

    # Added 2026-08-13, after discovering the cluster had been discarding
    # every log it produced since it was created. GKE is configured with
    # loggingService = logging.googleapis.com/kubernetes and SYSTEM_COMPONENTS
    # + WORKLOADS enabled, and the node SA holds logging.logWriter via
    # container.defaultNodeServiceAccount (iam.tf) — but with the API off at
    # the project level the writes go nowhere, silently. Nothing errors; the
    # logs simply do not exist.
    #
    # Why this wasn't caught: creating the cluster auto-enables a pile of
    # APIs as dependencies of container.googleapis.com (monitoring, autoscaling,
    # gkebackup, telemetry, ...), and monitoring.googleapis.com is among them
    # — so metrics worked and it looked like observability was fine.
    # logging.googleapis.com is NOT auto-enabled, which is the whole trap:
    # the half that got enabled for free hid the half that didn't.
    #
    # monitoring is listed explicitly even though GKE turns it on anyway.
    # An API this platform depends on should be declared by the layer that
    # owns dependencies, not inherited as a side effect of creating a cluster
    # — otherwise a rebuild's observability rests on undocumented GKE
    # behavior. Same "assume nothing exists" logic as the rest of this list.
    "logging.googleapis.com",    # cluster + NAT logs; the C-23 egress evidence path
    "monitoring.googleapis.com", # GKE metrics + managed Prometheus (auto-enabled by GKE; pinned here on purpose)

    # Added for M2 (C-07: a database from a claim). Both are prerequisites of
    # a private-IP Cloud SQL instance, and Google's Cloud SQL private-IP page
    # (read 2026-09-16) names exactly this set — sqladmin, compute,
    # servicenetworking — as what a new project must have on. Skipping either
    # fails instance creation with SERVICE_NETWORKING_NOT_ENABLED or
    # NETWORK_NOT_PEERED, and because the instance is created by the engine
    # (Config Connector since M2b, Crossplane in M2) rather than Terraform the
    # failure shows up as a Kubernetes object stuck in an error loop, not as
    # a failed apply.
    #
    # servicenetworking is listed HERE while the thing that uses it — the
    # Private Services Access allocated range and peering — lives in
    # 1-network. That split is the existing layer rule, not an exception:
    # layer 0 owns "what this project may do", layer 1 owns reachability,
    # which persists across cluster rebuilds. Layers apply in order, so the
    # API is on before 1-network's psa.tf runs.
    #
    # The alternative for sqladmin was a ProjectService managed resource from
    # Crossplane (the kind exists), which would have made it a PR instead of
    # an apply — rejected because it needs the provider identity to hold
    # service-usage admin and would make the platform the first thing that
    # enables APIs for itself. Layer 0 already owns this list; keep it here.
    "sqladmin.googleapis.com",          # Cloud SQL instances/databases/users created by the engine (Config Connector since M2b, Crossplane in M2)
    "servicenetworking.googleapis.com", # Private Services Access peering for private-IP Cloud SQL (1-network/psa.tf)

    # Added for M2b (ADR-0019 §5). Nothing in the platform calls it: it is
    # what the operator's fourth pre-session read needs. Policy Analyzer
    # (`gcloud asset analyze-iam-policy`) answers "what can the engine's
    # identity actually do", across every allow policy at or below the
    # organisation, which the project-level reads of ADR-0018 §6 cannot see.
    # Enabled in the same layer-0 apply ADR-0017 §1 already declares for the
    # engine's identity, so it is not a new crossing. Harmless for a
    # Crossplane rebuild: an enabled API does nothing until something calls it.
    "cloudasset.googleapis.com",

    # Added for M3b (ADR-0021 §12), the layer-0 half of the edge crossings.
    # certificatemanager: the DNS authorization, the Google-managed
    # certificate and the certificate map the external Gateway attaches by
    # annotation (1-network/edge_certs.tf). dns: the public zone, the private
    # zone and their records (1-network/dns.tf). Neither was on this list
    # before; the 2026-10-27 plan shows both as additions.
    #
    # NOT added, on purpose: networkservices.googleapis.com. ADR-0021 §12 says
    # "if needed". GKE's "Deploying Gateways" page (read 2026-10-27) lists the
    # GKE API as the only API prerequisite, a proxy-only subnet for the
    # regional class, and does not mention networkservices or Traffic
    # Director; the "Secure a Gateway" page (same date) attaches a
    # Certificate Manager map by the networking.gke.io/certmap annotation and
    # names no other API either. [I: neither page rules it out for a
    # single-cluster Gateway, they are silent. If the first Gateway sits in
    # a failed state naming networkservices, add it here; it is a one-line
    # change and one more layer-0 apply, counted by C-01.]
    "certificatemanager.googleapis.com", # certificate, DNS authorization, certificate map (1-network/edge_certs.tf)
    "dns.googleapis.com",                # Cloud DNS zones and records (1-network/dns.tf)

    # Added 2026-12-01 for a stand-up from an empty project
    # (docs/STAND-UP.md, step 3). Nothing in the platform calls it: it is
    # what the operator's `gcloud identity groups` calls need on the project
    # they pass as --billing-project (README, runbook step 5A). On the
    # reference project it was enabled by hand on 2026-09-16, so there this
    # line only brings an API that is already on under Terraform, and the
    # apply that does so is one more layer-0 apply, counted by C-01.
    # policytroubleshooter, the other API enabled by hand that day, stays
    # out: it was a diagnostic and no step needs it.
    "cloudidentity.googleapis.com", # quota project for `gcloud identity groups` (README, runbook step 5A)
  ]
}

resource "google_project_service" "this" {
  for_each = toset(local.services)

  project = google_project.this.project_id
  service = each.value

  # Deliberately false: destroying this layer (which we don't expect to do
  # often — see README) must not disable APIs out from under a still-running
  # cluster or a partial teardown. Services are free to have enabled; there's
  # no cost reason to auto-disable them.
  disable_on_destroy = false
}

# State bucket for every later layer. Created here (not by hand) so the
# bucket is itself reproducible, but it lives in the layer that's cheap to
# keep — tearing down 2-cluster (and 3-argocd with it) never touches this.
# 1-network also persists (see its README section) but that's a design
# choice about the network, not a property of this bucket.
resource "google_storage_bucket" "tfstate" {
  name     = local.tfstate_bucket
  project  = google_project.this.project_id
  location = var.region

  # Terraform state history is the whole point of versioning here — it's the
  # only way to recover from a bad state write.
  versioning {
    enabled = true
  }

  # Uniform bucket-level access instead of per-object ACLs: this bucket only
  # ever holds Terraform state, and IAM-only access is simpler to reason
  # about and audit than mixed ACL/IAM.
  uniform_bucket_level_access = true

  depends_on = [google_project_service.this]
}
