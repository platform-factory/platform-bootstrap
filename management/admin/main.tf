# What only an owner may change: the deployer's rights, GitHub's login to it and the controllers'
# rights. The deployer applies core and gitops. It must never apply this, or it could widen itself.
# Every grant here adds one line to a list. None of them replaces a list.
locals {
  deployer  = google_service_account.deployer.member
  kcc       = "serviceAccount:pf-management-kcc@${var.project_id}.iam.gserviceaccount.com"
  accounts  = "projects/${var.project_id}/serviceAccounts"
  installed = ["pf-management-nodes", "pf-management-kcc", "pf-child-installer"]

  node_grants_only           = "api.getAttribute('iam.googleapis.com/modifiedGrantsByRole', []).hasOnly(['roles/container.defaultNodeServiceAccount','roles/artifactregistry.reader'])"
  management_names           = [for name in local.installed : "resource.name.endsWith('/serviceAccounts/${name}@${var.project_id}.iam.gserviceaccount.com')"]
  only_management_identities = "resource.type == 'iam.googleapis.com/ServiceAccount' && (${join(" || ", local.management_names)})"

  deployer_roles = toset([
    "artifactregistry.admin",
    "compute.networkAdmin",
    "container.admin",
    "iam.serviceAccountCreator",
    "serviceusage.serviceUsageConsumer",
  ])
  deployer_limited_roles = {
    "iam.serviceAccountAdmin"         = { title = "OnlyManagementIdentities", expression = local.only_management_identities }
    "iam.serviceAccountUser"          = { title = "OnlyManagementIdentities", expression = local.only_management_identities }
    "resourcemanager.projectIamAdmin" = { title = "NodeGrantsOnly", expression = local.node_grants_only }
  }
  deployer_accounts = {
    pf-management-nodes = "roles/iam.serviceAccountUser"
    pf-management-kcc   = "roles/iam.serviceAccountAdmin"
    pf-child-installer  = "roles/iam.serviceAccountAdmin"
  }
  kcc_folder_roles = toset(["resourcemanager.projectCreator", "compute.xpnAdmin"])
}

resource "google_service_account" "deployer" {
  account_id   = "pf-deployer"
  display_name = "Platform Factory management deployer"
  lifecycle { prevent_destroy = true }
}

resource "google_project_iam_custom_role" "read_bindings" {
  role_id     = "pfReadProjectBindings"
  title       = "Read management grants for Terraform"
  permissions = ["resourcemanager.projects.get", "resourcemanager.projects.getIamPolicy"]
}

resource "google_project_iam_member" "deployer_reads" {
  project = var.project_id
  role    = google_project_iam_custom_role.read_bindings.name
  member  = local.deployer
}

resource "google_project_iam_member" "deployer" {
  for_each = local.deployer_roles
  project  = var.project_id
  role     = "roles/${each.key}"
  member   = local.deployer
}

resource "google_project_iam_member" "deployer_limited" {
  for_each = local.deployer_limited_roles
  project  = var.project_id
  role     = "roles/${each.key}"
  member   = local.deployer
  condition {
    title      = each.value.title
    expression = each.value.expression
  }
}

resource "google_service_account_iam_member" "deployer" {
  for_each           = local.deployer_accounts
  service_account_id = "${local.accounts}/${each.key}@${var.project_id}.iam.gserviceaccount.com"
  role               = each.value
  member             = local.deployer
}

resource "google_storage_bucket_iam_member" "deployer_state" {
  bucket = "${var.project_id}-state"
  role   = "roles/storage.objectAdmin"
  member = local.deployer
}

resource "google_service_account_iam_member" "owner_acts_as_deployer" {
  service_account_id = google_service_account.deployer.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "user:${var.owner_email}"
}

# GitHub's login to the deployer. Switched off: nobody uses it while this repository is public.
resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "pf-github"
  display_name              = "Platform Factory CI"
  lifecycle { prevent_destroy = true }
}

resource "google_iam_workload_identity_pool_provider" "bootstrap" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "bootstrap"
  disabled                           = true
  attribute_mapping = {
    "google.subject"                = "assertion.sub"
    "attribute.repository_id"       = "assertion.repository_id"
    "attribute.repository_owner_id" = "assertion.repository_owner_id"
  }
  attribute_condition = join(" && ", [
    "assertion.repository_owner_id=='${var.github_owner_id}'",
    "assertion.repository_id=='${var.bootstrap_repository_id}'",
    "assertion.ref=='refs/heads/main'",
    "assertion.event_name=='workflow_dispatch'",
    "assertion.workflow_ref=='${var.github_owner}/platform-bootstrap/.github/workflows/management.yml@refs/heads/main'",
  ])
  oidc { issuer_uri = "https://token.actions.githubusercontent.com" }
  lifecycle { prevent_destroy = true }
}

resource "google_service_account_iam_member" "github_acts_as_deployer" {
  service_account_id = google_service_account.deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository_id/${var.bootstrap_repository_id}"
}

# The controller that builds environments.
resource "google_folder_iam_member" "kcc" {
  for_each = local.kcc_folder_roles
  folder   = "folders/${var.folder_id}"
  role     = "roles/${each.key}"
  member   = local.kcc
}

resource "google_project_iam_member" "kcc_uses_services" {
  project = var.project_id
  role    = "roles/serviceusage.serviceUsageConsumer"
  member  = local.kcc
}

resource "google_billing_account_iam_member" "kcc" {
  billing_account_id = var.billing_account
  role               = "roles/billing.user"
  member             = local.kcc
}
