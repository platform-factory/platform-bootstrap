# Run this through ../../check.sh. Mocked providers cannot import, so it tests a copy without imports.tf.
mock_provider "google" {}

# Google makes up these names. Fix them, so the plan can show who gets what.
override_resource {
  target          = google_service_account.access
  override_during = plan
  values = {
    name   = "projects/pf-managed-example/serviceAccounts/pf-platform-access@pf-managed-example.iam.gserviceaccount.com"
    member = "serviceAccount:pf-platform-access@pf-managed-example.iam.gserviceaccount.com"
  }
}

override_resource {
  target          = google_service_account.deployer
  override_during = plan
  values = {
    name   = "projects/pf-managed-example/serviceAccounts/pf-deployer@pf-managed-example.iam.gserviceaccount.com"
    member = "serviceAccount:pf-deployer@pf-managed-example.iam.gserviceaccount.com"
  }
}

override_resource {
  target          = google_project_iam_custom_role.image_access
  override_during = plan
  values          = { name = "projects/pf-managed-example/roles/pfManageImageAccess" }
}

variables {
  project_id              = "pf-managed-example"
  folder_id               = "123456789012"
  billing_account         = "000000-AAAAAA-000000"
  owner_email             = "owner@example.com"
  github_owner            = "example-org"
  github_owner_id         = "145"
  bootstrap_repository_id = "420"
  github_login_disabled   = true
}

# Expected values are written out, so a change to a shared local fails here.
run "limits" {
  command = plan

  assert {
    condition = (
      google_folder_iam_member.access_nodes.folder == "folders/123456789012" &&
      google_folder_iam_member.access_nodes.role == "roles/resourcemanager.projectIamAdmin" &&
      google_folder_iam_member.access_nodes.member == "serviceAccount:pf-platform-access@pf-managed-example.iam.gserviceaccount.com" &&
      length(google_folder_iam_member.access_nodes.condition) == 1 &&
      try(google_folder_iam_member.access_nodes.condition[0].title, "") == "NodeGrantsOnly" &&
      try(google_folder_iam_member.access_nodes.condition[0].expression, "") == "api.getAttribute('iam.googleapis.com/modifiedGrantsByRole', []).hasOnly(['roles/container.defaultNodeServiceAccount','roles/artifactregistry.reader'])"
    )
    error_message = "On the folder, pf-platform-access may only give or take away the two machine roles."
  }

  assert {
    condition = (
      toset(keys(google_folder_iam_member.kcc)) == toset(["resourcemanager.projectCreator", "compute.xpnAdmin"]) &&
      alltrue([for grant in google_folder_iam_member.kcc : grant.member == "serviceAccount:pf-management-kcc@pf-managed-example.iam.gserviceaccount.com"])
    )
    error_message = "The other folder grants belong to the controller that builds environments."
  }

  assert {
    condition = (
      google_project_iam_custom_role.image_access.role_id == "pfManageImageAccess" &&
      toset(google_project_iam_custom_role.image_access.permissions) == toset([
        "artifactregistry.repositories.get",
        "artifactregistry.repositories.getIamPolicy",
        "artifactregistry.repositories.setIamPolicy",
        "iam.serviceAccounts.get",
        "iam.serviceAccounts.getIamPolicy",
        "iam.serviceAccounts.setIamPolicy",
        "iam.googleapis.com/workloadIdentityPoolProviders.get",
        "iam.googleapis.com/workloadIdentityPoolProviders.update",
      ])
    )
    error_message = "The custom role holds exactly eight permissions, with no create and no delete."
  }

  assert {
    condition = (
      google_artifact_registry_repository_iam_member.access_registry.project == "pf-managed-example" &&
      google_artifact_registry_repository_iam_member.access_registry.location == "us-central1" &&
      google_artifact_registry_repository_iam_member.access_registry.repository == "workloads" &&
      google_service_account_iam_member.access_publisher.service_account_id == "projects/pf-managed-example/serviceAccounts/pf-image-publisher@pf-managed-example.iam.gserviceaccount.com" &&
      google_iam_workload_identity_pool_iam_member.access_publish_rule.project == "pf-managed-example" &&
      google_iam_workload_identity_pool_iam_member.access_publish_rule.workload_identity_pool_id == "pf-images" &&
      alltrue([
        for grant in [
          google_artifact_registry_repository_iam_member.access_registry,
          google_service_account_iam_member.access_publisher,
          google_iam_workload_identity_pool_iam_member.access_publish_rule,
          ] : (
          grant.role == "projects/pf-managed-example/roles/pfManageImageAccess" &&
          grant.member == "serviceAccount:pf-platform-access@pf-managed-example.iam.gserviceaccount.com"
        )
      ])
    )
    error_message = "The custom role applies to the workloads registry, the publisher account and the pf-images pool only."
  }

  assert {
    condition = (
      google_service_account_iam_member.access_controller.service_account_id == "projects/pf-managed-example/serviceAccounts/pf-platform-access@pf-managed-example.iam.gserviceaccount.com" &&
      google_service_account_iam_member.access_controller.role == "roles/iam.workloadIdentityUser" &&
      google_service_account_iam_member.access_controller.member == "serviceAccount:pf-managed-example.svc.id.goog[cnrm-system/cnrm-controller-manager-platform-access]"
    )
    error_message = "Only the platform-access controller may act as pf-platform-access."
  }

  # These roles reach the whole project, so the list is fixed.
  assert {
    condition = toset([for grant in google_project_iam_member.deployer : grant.role]) == toset([
      "roles/artifactregistry.admin",
      "roles/compute.networkAdmin",
      "roles/container.admin",
      "roles/iam.serviceAccountCreator",
      "roles/serviceusage.serviceUsageConsumer",
    ])
    error_message = "The deployer holds exactly these five roles without a limit."
  }

  assert {
    condition = (
      toset([for grant in google_project_iam_member.deployer_limited : grant.role]) == toset([
        "roles/iam.serviceAccountAdmin",
        "roles/iam.serviceAccountUser",
        "roles/resourcemanager.projectIamAdmin",
      ]) &&
      { for role, grant in google_project_iam_member.deployer_limited : role => join(",", grant.condition[*].title) } == {
        "iam.serviceAccountAdmin"         = "OnlyManagementIdentities"
        "iam.serviceAccountUser"          = "OnlyManagementIdentities"
        "resourcemanager.projectIamAdmin" = "NodeGrantsOnly"
      } &&
      alltrue([
        for role in ["iam.serviceAccountAdmin", "iam.serviceAccountUser"] :
        try(google_project_iam_member.deployer_limited[role].condition[0].expression, "") == "resource.type == 'iam.googleapis.com/ServiceAccount' && (resource.name.endsWith('/serviceAccounts/pf-management-nodes@pf-managed-example.iam.gserviceaccount.com') || resource.name.endsWith('/serviceAccounts/pf-management-kcc@pf-managed-example.iam.gserviceaccount.com') || resource.name.endsWith('/serviceAccounts/pf-child-installer@pf-managed-example.iam.gserviceaccount.com'))"
      ]) &&
      try(google_project_iam_member.deployer_limited["resourcemanager.projectIamAdmin"].condition[0].expression, "") == "api.getAttribute('iam.googleapis.com/modifiedGrantsByRole', []).hasOnly(['roles/container.defaultNodeServiceAccount','roles/artifactregistry.reader'])"
    )
    error_message = "The deployer's three limited roles must keep their limits."
  }

  assert {
    condition     = google_iam_workload_identity_pool_provider.bootstrap.disabled == true
    error_message = "GitHub's login must be off when the installation says so."
  }
}

run "github_login_on" {
  command = plan
  variables {
    github_login_disabled = false
  }
  assert {
    condition     = google_iam_workload_identity_pool_provider.bootstrap.disabled == false
    error_message = "GitHub's login must be on when the installation says so."
  }
}
