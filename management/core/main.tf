variable "project_id" {
  type        = string
  description = "Dedicated management project. The operator provides its GCS backend and enabled APIs."
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id)) && var.project_id != "platform-factory-ref"
    error_message = "Use an explicit management project ID distinct from the old reference project."
  }
}

variable "region" {
  type    = string
  default = "us-central1"
}

variable "zone" {
  type    = string
  default = "us-central1-a"
  validation {
    condition     = startswith(var.zone, "${var.region}-")
    error_message = "The management cluster zone must be in the subnet region."
  }
}

variable "cluster_name" {
  type    = string
  default = "pf-management"
}

resource "google_compute_network" "management" {
  name                    = "pf-management"
  auto_create_subnetworks = false
  lifecycle { prevent_destroy = true }
}

resource "google_compute_subnetwork" "management" {
  name                     = "pf-management"
  network                  = google_compute_network.management.id
  region                   = var.region
  ip_cidr_range            = "10.240.0.0/24"
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = "10.241.0.0/19"
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = "10.242.0.0/22"
  }
}

resource "google_compute_router" "management" {
  name    = "pf-management"
  network = google_compute_network.management.id
  region  = var.region
}

# Private nodes and pods need egress to GitHub. Restrict NAT to this subnet.
resource "google_compute_router_nat" "management" {
  name                               = "pf-management"
  region                             = var.region
  router                             = google_compute_router.management.name
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"
  subnetwork {
    name                    = google_compute_subnetwork.management.id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }
  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

resource "google_artifact_registry_repository" "image_cache" {
  for_each = {
    quay-io    = "https://quay.io"
    ghcr-io    = "https://ghcr.io"
    ecr-public = "https://public.ecr.aws"
  }
  location      = var.region
  repository_id = each.key
  format        = "DOCKER"
  mode          = "REMOTE_REPOSITORY"
  remote_repository_config {
    description = "Management image cache for ${each.key}"
    common_repository {
      uri = each.value
    }
  }
  lifecycle { prevent_destroy = true }
}

resource "google_service_account" "nodes" {
  account_id   = "pf-management-nodes"
  display_name = "Management GKE node identity"
}

resource "google_project_iam_member" "nodes" {
  for_each = toset(["roles/container.defaultNodeServiceAccount", "roles/artifactregistry.reader"])
  project  = var.project_id
  role     = each.key
  member   = "serviceAccount:${google_service_account.nodes.email}"
}

locals {
  controllers = {
    kcc       = { id = "pf-management-kcc", ksa = "cnrm-system/cnrm-controller-manager-environments" }
    installer = { id = "pf-child-installer", ksa = "environments/child-installer" }
  }
}

# This creates identities and allows each workload to assume only its own.
# Their downstream privileges are owned by a separate administrator.
resource "google_service_account" "controller" {
  for_each     = local.controllers
  account_id   = each.value.id
  display_name = "Platform management ${each.key}"
  lifecycle { prevent_destroy = true }
}

resource "google_service_account_iam_member" "workload" {
  for_each           = local.controllers
  service_account_id = google_service_account.controller[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${google_container_cluster.management.workload_identity_config[0].workload_pool}[${each.value.ksa}]"
}
