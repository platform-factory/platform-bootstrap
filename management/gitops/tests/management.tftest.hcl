# Terraform cannot mock ephemeral resource types. Configure the local
# google_client_config reader with a dummy token and mock all API consumers.
provider "google" {
  project      = "pf-managed-example"
  access_token = "offline-placeholder"
}
mock_provider "helm" {}

variables {
  project_id   = "pf-managed-example"
  state_bucket = "pf-managed-example-state"
}

override_data {
  target = data.terraform_remote_state.core
  values = {
    outputs = {
      project_id           = "pf-managed-example"
      region               = "us-central1"
      cluster_dns_endpoint = "test.us-central1.gke.goog"
      kcc_email            = "pf-management-kcc@pf-managed-example.iam.gserviceaccount.com"
      installer_email      = "pf-child-installer@pf-managed-example.iam.gserviceaccount.com"
    }
  }
}

run "management_only" {
  command = plan

  assert {
    condition = (
      helm_release.argocd.version == "10.2.2" &&
      yamldecode(helm_release.argocd.values[0]).global.image.repository == "us-central1-docker.pkg.dev/pf-managed-example/quay-io/argoproj/argocd" &&
      yamldecode(helm_release.root.values[0]).autoSync &&
      yamldecode(helm_release.root.values[0]).managementProject == var.project_id &&
      helm_release.root.name == "management-root"
    )
    error_message = "Only bootstrap the management root with the correct project and mirrors."
  }
}

run "pause_on_restore" {
  command = plan
  variables {
    auto_sync = false
  }
  assert {
    condition     = !yamldecode(helm_release.root.values[0]).autoSync
    error_message = "Restore must support pausing the initial root application."
  }
}

run "reject_foreign_state" {
  command = plan
  variables {
    project_id = "unrelated-project"
  }
  expect_failures = [data.terraform_remote_state.core]
}
