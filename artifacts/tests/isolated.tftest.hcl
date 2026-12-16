mock_provider "google" {}

variables {
  project        = "example-platform"
  reviewer_group = "review@example.invalid"
  node_emails    = ["node@example-child.iam.gserviceaccount.com"]
  promoter_email = "promote@example-platform.iam.gserviceaccount.com"
  signing = {
    provider     = "openbao"
    signer_email = "pf-signer@example-platform.iam.gserviceaccount.com"
    key_ref      = "openbao://platform-builds"
  }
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
      google_iam_workload_identity_pool_provider.publish["10001"].attribute_condition == "assertion.repository_owner=='example-enterprise'&&assertion.repository_owner_id=='123'&&assertion.repository_id=='10001'&&assertion.repository_visibility=='private'&&assertion.runner_environment=='github-hosted'&&assertion.ref=='refs/heads/main'&&assertion.event_name=='push'&&assertion.job_workflow_sha=='bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'&&assertion.job_workflow_ref=='example-enterprise/platform-workflows/.github/workflows/publish.yml@bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'" &&
      length(data.google_kms_crypto_key_version.signer) == 0 &&
      length(google_project_iam_custom_role.signer) == 0 &&
      length(google_kms_crypto_key_iam_member.signer) == 0
    )
    error_message = "Candidate import, promotion and approved image reads must stay separate."
  }
}

run "kms_grant" {
  command = plan
  variables {
    signing = {
      provider     = "gcp-kms"
      signer_email = "pf-signer@example-platform.iam.gserviceaccount.com"
      key_ref      = "gcpkms://projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/versions/3"
    }
  }
  override_data {
    target = data.google_kms_crypto_key_version.signer["selected"]
    values = {
      algorithm = "EC_SIGN_P256_SHA256"
      state     = "ENABLED"
      name      = "projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/cryptoKeyVersions/3"
    }
  }
  assert {
    condition = (
      length(google_kms_crypto_key_iam_member.signer) == 1 &&
      google_kms_crypto_key_iam_member.signer["selected"].crypto_key_id == "projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf" &&
      google_kms_crypto_key_iam_member.signer["selected"].member == "serviceAccount:pf-signer@example-platform.iam.gserviceaccount.com" &&
      data.google_kms_crypto_key_version.signer["selected"].version == 3 &&
      google_project_iam_custom_role.signer["selected"].project == "example-platform" &&
      toset(google_project_iam_custom_role.signer["selected"].permissions) == toset([
        "cloudkms.cryptoKeys.get", "cloudkms.cryptoKeyVersions.get",
        "cloudkms.cryptoKeyVersions.viewPublicKey", "cloudkms.cryptoKeyVersions.useToSign"
      ]) &&
      strcontains(google_iam_workload_identity_pool_provider.publish["10001"].attribute_condition, "/publish.yml@") &&
      strcontains(google_artifact_registry_repository_iam_policy.images["pf-candidates"].policy_data, "pf-signer@") &&
      !strcontains(google_artifact_registry_repository_iam_policy.images["pf-approved"].policy_data, "pf-signer@")
    )
    error_message = "Only the dedicated signer may use the selected key."
  }
}

run "enterprise_native" {
  command = plan
  variables { signing = { provider = "github-native" } }
  assert {
    condition = (
      endswith(google_iam_workload_identity_pool_provider.publish["10001"].attribute_condition, "assertion.job_workflow_ref=='example-enterprise/platform-workflows/.github/workflows/publish-native.yml@bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'") &&
      length(data.google_kms_crypto_key_version.signer) == 0 &&
      length(google_project_iam_custom_role.signer) == 0 &&
      length(google_kms_crypto_key_iam_member.signer) == 0 &&
      !strcontains(google_artifact_registry_repository_iam_policy.images["pf-candidates"].policy_data, "pf-signer@")
    )
    error_message = "Native attestation needs the private, separately pinned Enterprise workflow and no external signer."
  }
}

run "unconfigured" {
  command = plan
  variables {
    signing    = {}
    publishers = {}
  }
  assert {
    condition = (
      length(google_iam_workload_identity_pool_provider.publish) == 0 &&
      length(google_kms_crypto_key_iam_member.signer) == 0
    )
    error_message = "There must be no active trust or key grant on an empty installation."
  }
}

run "refuse_publisher_without_signer" {
  command = plan
  variables { signing = {} }
  expect_failures = [var.signing]
}

run "refuse_publisher_as_signer" {
  command = plan
  variables {
    signing = { provider = "openbao", signer_email = "pf-candidate@example-platform.iam.gserviceaccount.com", key_ref = "openbao://trial" }
  }
  expect_failures = [var.signing]
}

run "refuse_promoter_as_signer" {
  command = plan
  variables {
    signing = { provider = "openbao", signer_email = "promote@example-platform.iam.gserviceaccount.com", key_ref = "openbao://trial" }
  }
  expect_failures = [var.signing]
}

run "refuse_node_as_signer" {
  command = plan
  variables {
    node_emails = ["pf-signer@example-platform.iam.gserviceaccount.com"]
    candidate_access_review = {
      repository     = "projects/example-platform/locations/us-central1/repositories/pf-candidates"
      node_download  = { "pf-signer@example-platform.iam.gserviceaccount.com" = "denied" }
      receipt_digest = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    }
  }
  expect_failures = [var.signing]
}

run "refuse_cross_provider" {
  command = plan
  variables {
    signing = { provider = "openbao", signer_email = "pf-signer@example-platform.iam.gserviceaccount.com", key_ref = "gcpkms://projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/versions/3" }
  }
  expect_failures = [var.signing]
}

run "refuse_extra_native_key" {
  command = plan
  variables {
    signing = { provider = "github-native", signer_email = "pf-signer@example-platform.iam.gserviceaccount.com", key_ref = "openbao://trial" }
  }
  expect_failures = [var.signing]
}

run "refuse_unpinned_kms" {
  command = plan
  variables {
    signing = { provider = "gcp-kms", signer_email = "pf-signer@example-platform.iam.gserviceaccount.com", key_ref = "gcpkms://projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf" }
  }
  expect_failures = [var.signing]
}

run "refuse_foreign_kms_project" {
  command = plan
  variables {
    signing = { provider = "gcp-kms", signer_email = "pf-signer@example-platform.iam.gserviceaccount.com", key_ref = "gcpkms://projects/other-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/versions/1" }
  }
  expect_failures = [var.signing]
}

run "refuse_unusable_version" {
  command = plan
  variables {
    signing = {
      provider     = "gcp-kms"
      signer_email = "pf-signer@example-platform.iam.gserviceaccount.com"
      key_ref      = "gcpkms://projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/versions/3"
    }
  }
  override_data {
    target = data.google_kms_crypto_key_version.signer["selected"]
    values = {
      algorithm = "EC_SIGN_P256_SHA256"
      state     = "DISABLED"
      name      = "projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/cryptoKeyVersions/3"
    }
  }
  expect_failures = [data.google_kms_crypto_key_version.signer]
}

run "refuse_signing_algorithm_mismatch" {
  command = plan
  variables {
    signing = {
      provider     = "gcp-kms"
      signer_email = "pf-signer@example-platform.iam.gserviceaccount.com"
      key_ref      = "gcpkms://projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/versions/3"
    }
  }
  override_data {
    target = data.google_kms_crypto_key_version.signer["selected"]
    values = {
      algorithm = "EC_SIGN_P384_SHA384"
      state     = "ENABLED"
      name      = "projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/cryptoKeyVersions/3"
    }
  }
  expect_failures = [data.google_kms_crypto_key_version.signer]
}

run "refuse_other_version" {
  command = plan
  variables {
    signing = {
      provider     = "gcp-kms"
      signer_email = "pf-signer@example-platform.iam.gserviceaccount.com"
      key_ref      = "gcpkms://projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/versions/3"
    }
  }
  override_data {
    target = data.google_kms_crypto_key_version.signer["selected"]
    values = {
      algorithm = "EC_SIGN_P256_SHA256"
      state     = "ENABLED"
      name      = "projects/example-platform/locations/us-central1/keyRings/builds/cryptoKeys/pf/cryptoKeyVersions/4"
    }
  }
  expect_failures = [data.google_kms_crypto_key_version.signer]
}

run "refuse_unknown_signing_provider" {
  command = plan
  variables {
    signing = { provider = "typo", signer_email = "pf-signer@example-platform.iam.gserviceaccount.com", key_ref = "openbao://trial" }
  }
  expect_failures = [var.signing]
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
