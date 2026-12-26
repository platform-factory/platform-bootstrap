# Terraform cannot mock ephemeral resource types. Configure the local
# google_client_config reader with a dummy token and mock all API consumers.
provider "google" {
  project      = "pf-managed-example"
  access_token = "offline-placeholder"
}
mock_provider "helm" {}

variables {
  project_id          = "pf-managed-example"
  state_bucket        = "pf-managed-example-state"
  github_owner        = "example-org"
  management_revision = "1234567890abcdef1234567890abcdef12345678"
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
      yamldecode(helm_release.argocd.values[0]).global.image.tag == "v3.4.19" &&
      !yamldecode(helm_release.root.values[0]).autoSync &&
      yamldecode(helm_release.root.values[0]).githubOwner == var.github_owner &&
      yamldecode(helm_release.root.values[0]).managementRevision == var.management_revision &&
      yamldecode(helm_release.root.values[0]).managementProject == var.project_id &&
      helm_release.root.name == "management-root"
    )
    error_message = "Only bootstrap the management root with the correct project and mirrors."
  }
}

run "explicit_sync" {
  command = plan
  variables {
    auto_sync           = true
    github_owner        = "test-3"
    management_revision = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  assert {
    condition = (
      yamldecode(helm_release.root.values[0]).autoSync &&
      yamldecode(helm_release.root.values[0]).githubOwner == var.github_owner &&
      yamldecode(helm_release.root.values[0]).managementRevision == var.management_revision
    )
    error_message = "Only enable automatic sync for the explicitly selected source."
  }
}

run "accept_upstream" {
  command = plan
  variables {
    github_owner = "platform-factory"
  }
  assert {
    condition     = yamldecode(helm_release.root.values[0]).githubOwner == "platform-factory"
    error_message = "This organization must be able to install its own repositories."
  }
}

run "reject_invalid_owner" {
  command = plan
  variables {
    github_owner = "example/other"
  }
  expect_failures = [var.github_owner]
}

run "reject_noncanonical_owner" {
  command = plan
  variables {
    github_owner = "Example-Org"
  }
  expect_failures = [var.github_owner]
}

run "reject_numeric_prefix" {
  command = plan
  variables {
    github_owner = "3-example"
  }
  expect_failures = [var.github_owner]
}

run "reject_branch" {
  command = plan
  variables {
    management_revision = "main"
  }
  expect_failures = [var.management_revision]
}

run "reject_null_revision" {
  command = plan
  variables {
    management_revision = "0000000000000000000000000000000000000000"
  }
  expect_failures = [var.management_revision]
}

run "reject_foreign_state" {
  command = plan
  variables {
    project_id = "unrelated-project"
  }
  expect_failures = [data.terraform_remote_state.core]
}
