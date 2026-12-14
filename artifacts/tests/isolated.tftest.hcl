mock_provider "google" {}

variables {
  project        = "example-platform"
  reviewer_group = "review@example.invalid"
  node_emails    = ["node@example-platform.iam.gserviceaccount.com"]
  promoter_email = "promote@example-platform.iam.gserviceaccount.com"
  publishers = {
    "10001" = { owner_id = "123", workflow_sha = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb" }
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
      google_iam_workload_identity_pool_provider.publish["10001"].attribute_condition == "assertion.repository_owner_id=='123'&&assertion.repository_id=='10001'&&assertion.ref=='refs/heads/main'&&assertion.event_name=='push'&&assertion.job_workflow_ref=='platform-factory/platform-workflows/.github/workflows/publish.yml@bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'"
    )
    error_message = "Candidate import, promotion and approved image reads must stay separate."
  }
}

run "refuse_node_publisher" {
  command = plan
  variables { node_emails = ["pf-candidate@example-platform.iam.gserviceaccount.com"] }
  expect_failures = [google_artifact_registry_repository.images]
}
run "refuse_floating_pin" {
  command = plan
  variables { publishers = { "10001" = { owner_id = "123", workflow_sha = "main" } } }
  expect_failures = [var.publishers]
}
