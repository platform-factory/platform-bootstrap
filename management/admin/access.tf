# The identity that applies the platform-access repository. It can give or take away the two machine
# roles, for anyone, in the environment projects, and no other role there. It also decides who may
# upload or download service images.
resource "google_service_account" "access" {
  account_id   = "pf-platform-access"
  display_name = "Applies the platform-access repository"
  lifecycle { prevent_destroy = true }
}

resource "google_service_account_iam_member" "access_controller" {
  service_account_id = google_service_account.access.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[cnrm-system/cnrm-controller-manager-platform-access]"
}

# On the folder, so a new environment's projects have it from their first second.
resource "google_folder_iam_member" "access_nodes" {
  folder = "folders/${var.folder_id}"
  role   = "roles/resourcemanager.projectIamAdmin"
  member = google_service_account.access.member
  condition {
    title      = "NodeGrantsOnly"
    expression = local.node_grants_only
  }
}

# No create and no delete, so a mistake cannot remove the registry, the account or the publish rule.
resource "google_project_iam_custom_role" "image_access" {
  role_id = "pfManageImageAccess"
  title   = "Manage who may upload and download images"
  permissions = [
    "artifactregistry.repositories.get",
    "artifactregistry.repositories.getIamPolicy",
    "artifactregistry.repositories.setIamPolicy",
    "iam.serviceAccounts.get",
    "iam.serviceAccounts.getIamPolicy",
    "iam.serviceAccounts.setIamPolicy",
    "iam.googleapis.com/workloadIdentityPoolProviders.get",
    "iam.googleapis.com/workloadIdentityPoolProviders.update",
  ]
}

# On these three objects only, so the role reaches no other account.
resource "google_artifact_registry_repository_iam_member" "access_registry" {
  project    = var.project_id
  location   = "us-central1"
  repository = "workloads"
  role       = google_project_iam_custom_role.image_access.name
  member     = google_service_account.access.member
}

resource "google_service_account_iam_member" "access_publisher" {
  service_account_id = "projects/${var.project_id}/serviceAccounts/pf-image-publisher@${var.project_id}.iam.gserviceaccount.com"
  role               = google_project_iam_custom_role.image_access.name
  member             = google_service_account.access.member
}

resource "google_iam_workload_identity_pool_iam_member" "access_publish_rule" {
  project                   = var.project_id
  workload_identity_pool_id = "pf-images"
  role                      = google_project_iam_custom_role.image_access.name
  member                    = google_service_account.access.member
}
