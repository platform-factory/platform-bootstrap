mock_provider "google" {}

variables {
  project        = "example-platform"
  reviewer_group = "review@example.invalid"
  node_emails    = ["node@example-child.iam.gserviceaccount.com"]
  promoter_email = "promote@example-platform.iam.gserviceaccount.com"
  candidate_access_review = {
    repository     = "projects/example-platform/locations/us-central1/repositories/pf-candidates"
    node_download  = { "node@example-child.iam.gserviceaccount.com" = "denied" }
    receipt_digest = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  }
  publishers = {
    "10001" = { owner = "example-enterprise", owner_id = "123", workflow_sha = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb" }
  }
}

run "split_registry" {
  command = plan
  assert {
    condition = (
      length(google_artifact_registry_repository.images) == 2 &&
      !strcontains(google_artifact_registry_repository_iam_policy.images["pf-candidates"].policy_data, "node@") &&
      strcontains(google_artifact_registry_repository_iam_policy.images["pf-candidates"].policy_data, "group:review@example.invalid") &&
      strcontains(google_artifact_registry_repository_iam_policy.images["pf-approved"].policy_data, "node@") &&
      !strcontains(google_artifact_registry_repository_iam_policy.images["pf-approved"].policy_data, "pf-candidate@") &&
      google_iam_workload_identity_pool_provider.publish["10001"].attribute_condition == "assertion.repository_owner=='example-enterprise'&&assertion.repository_owner_id=='123'&&assertion.repository_id=='10001'&&assertion.ref=='refs/heads/main'&&assertion.event_name=='push'&&assertion.job_workflow_sha=='bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'&&assertion.job_workflow_ref=='example-enterprise/platform-workflows/.github/workflows/publish.yml@bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'"
    )
    error_message = "Candidate import, promotion and approved image reads must stay separate."
  }
}

run "refuse_node_publisher" {
  command = plan
  variables {
    node_emails = ["pf-candidate@example-platform.iam.gserviceaccount.com"]
    candidate_access_review = {
      repository     = "projects/example-platform/locations/us-central1/repositories/pf-candidates"
      node_download  = { "pf-candidate@example-platform.iam.gserviceaccount.com" = "denied" }
      receipt_digest = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    }
  }
  expect_failures = [google_artifact_registry_repository.images]
}
run "refuse_inherited_node_access" {
  command = plan
  variables {
    candidate_access_review = {
      repository     = "projects/example-platform/locations/us-central1/repositories/pf-candidates"
      node_download  = { "node@example-child.iam.gserviceaccount.com" = "allowed" }
      receipt_digest = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    }
  }
  expect_failures = [google_artifact_registry_repository.images]
}
run "refuse_missing_node_readback" {
  command = plan
  variables {
    node_emails = ["node@example-child.iam.gserviceaccount.com", "second@example-child.iam.gserviceaccount.com"]
  }
  expect_failures = [google_artifact_registry_repository.images]
}
run "refuse_other_project_readback" {
  command = plan
  variables { project = "different-project" }
  expect_failures = [google_artifact_registry_repository.images]
}
run "refuse_floating_pin" {
  command = plan
  variables { publishers = { "10001" = { owner = "example-enterprise", owner_id = "123", workflow_sha = "main" } } }
  expect_failures = [var.publishers]
}

run "refuse_untrusted_workflow_owner" {
  command = plan
  variables { publishers = { "10001" = { owner = "other/site", owner_id = "123", workflow_sha = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb" } } }
  expect_failures = [var.publishers]
}

run "refuse_zero_sha" {
  command = plan
  variables { publishers = { "10001" = { owner = "example-enterprise", owner_id = "123", workflow_sha = "0000000000000000000000000000000000000000" } } }
  expect_failures = [var.publishers]
}
