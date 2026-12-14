terraform {
  required_version = ">= 1.10.0"
  backend "gcs" {
    prefix = "enterprise/artifacts"
  }
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.42"
    }
  }
}

variable "project" { type = string }
variable "reviewer_group" {
  type = string
  validation {
    condition     = can(regex("^[a-z0-9.-]+@[a-z0-9.-]+$", var.reviewer_group))
    error_message = "Use a dedicated reviewer group."
  }
}
variable "promoter_email" { type = string }
variable "node_emails" { type = set(string) }
variable "candidate_access_review" {
  description = "Protected effective-access readback, including inherited rights and group membership. Every node must be denied artifact downloads."
  type = object({
    repository     = string
    node_download  = map(string)
    receipt_digest = string
  })
  nullable = false
}
variable "publishers" {
  type = map(object({
    owner        = string
    owner_id     = string
    workflow_sha = string
  }))
  default = {}
  validation {
    condition = alltrue([for repo, row in var.publishers :
      can(regex("^[1-9][0-9]{0,18}$", repo)) &&
      can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", row.owner)) &&
      try(length(row.owner) <= 39, false) &&
      can(regex("^[1-9][0-9]{0,18}$", row.owner_id)) &&
      can(regex("^[a-f0-9]{40}$", row.workflow_sha)) &&
      row.workflow_sha != "0000000000000000000000000000000000000000"
    ])
    error_message = "Require the adopter login, immutable owner and repository IDs, and a reviewed workflow SHA."
  }
}

locals {
  publisher    = "pf-candidate@${var.project}.iam.gserviceaccount.com"
  promoter     = "serviceAccount:${var.promoter_email}"
  node_members = [for email in var.node_emails : "serviceAccount:${email}"]
  access = {
    pf-candidates = {
      reader = [local.promoter, "group:${var.reviewer_group}"]
      writer = ["serviceAccount:${local.publisher}"]
    }
    pf-approved = {
      reader = local.node_members
      writer = [local.promoter]
    }
  }
}

resource "google_service_account" "publisher" {
  project    = var.project
  account_id = "pf-candidate"
}

resource "google_artifact_registry_repository" "images" {
  for_each      = local.access
  project       = var.project
  location      = "us-central1"
  repository_id = each.key
  format        = "DOCKER"
  docker_config { immutable_tags = true }
  lifecycle {
    prevent_destroy = true
    precondition {
      condition = (
        var.candidate_access_review.repository == "projects/${var.project}/locations/us-central1/repositories/pf-candidates" &&
        can(regex("^sha256:[0-9a-f]{64}$", var.candidate_access_review.receipt_digest)) &&
        toset(keys(var.candidate_access_review.node_download)) == var.node_emails &&
        alltrue([for access in values(var.candidate_access_review.node_download) : access == "denied"])
      )
      error_message = "Require reviewed denial of candidate downloads for every node. Project, folder, organization or group grants override repository isolation."
    }
    precondition {
      condition = (
        length(var.node_emails) > 0 &&
        alltrue([for email in concat(tolist(var.node_emails), [var.promoter_email]) :
        can(regex("^[a-z0-9-]+@[a-z0-9-]+\\.iam\\.gserviceaccount\\.com$", email))]) &&
        !contains(var.node_emails, local.publisher) &&
        !contains(var.node_emails, var.promoter_email) &&
        local.publisher != var.promoter_email
      )
      error_message = "Publisher, promoter and node identities must be distinct service accounts."
    }
  }
}

# Authoritative only for the two repositories created here. Leave preview grants untouched.
resource "google_artifact_registry_repository_iam_policy" "images" {
  for_each   = local.access
  project    = var.project
  location   = "us-central1"
  repository = google_artifact_registry_repository.images[each.key].repository_id
  policy_data = jsonencode({
    bindings = [for role, members in each.value : {
      role    = "roles/artifactregistry.${role}"
      members = members
    }]
  })
  depends_on = [google_service_account.publisher]
}

resource "google_iam_workload_identity_pool" "publisher" {
  for_each                  = var.publishers
  project                   = var.project
  workload_identity_pool_id = "pf-candidate-${each.key}"
}

resource "google_iam_workload_identity_pool_provider" "publish" {
  for_each                           = var.publishers
  project                            = var.project
  workload_identity_pool_id          = google_iam_workload_identity_pool.publisher[each.key].workload_identity_pool_id
  workload_identity_pool_provider_id = "publish"
  attribute_mapping = {
    "google.subject"          = "assertion.sub"
    "attribute.repository_id" = "assertion.repository_id"
  }
  attribute_condition = join("&&", [
    "assertion.repository_owner=='${each.value.owner}'",
    "assertion.repository_owner_id=='${each.value.owner_id}'",
    "assertion.repository_id=='${each.key}'",
    "assertion.ref=='refs/heads/main'",
    "assertion.event_name=='push'",
    "assertion.job_workflow_sha=='${each.value.workflow_sha}'",
    "assertion.job_workflow_ref=='${each.value.owner}/platform-workflows/.github/workflows/publish.yml@${each.value.workflow_sha}'",
  ])
  oidc { issuer_uri = "https://token.actions.githubusercontent.com" }
}

resource "google_service_account_iam_member" "publisher" {
  for_each           = var.publishers
  service_account_id = google_service_account.publisher.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.publisher[each.key].name}/attribute.repository_id/${each.key}"
  depends_on         = [google_iam_workload_identity_pool_provider.publish]
}
