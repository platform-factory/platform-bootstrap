mock_provider "google" {}

variables {
  security_project_id = "example-security"
  security_folder     = "12345678"
  billing_account     = "AAAAAA-BBBBBB-CCCCCC"
  log_sources = {
    folder         = "123456"
    projects       = ["example-workload", "example-ingest"]
    writer_project = "example-ingest"
    location       = "us-central1"
  }
}

run "managed_copy" {
  command = plan
  variables {
    investigator_group = "investigators@example.invalid"
  }
  assert {
    condition = (
      length(google_logging_project_bucket_config.records) == 3 &&
      google_logging_project_bucket_config.records["audit"].retention_days == 2555 &&
      alltrue([for b in google_logging_project_bucket_config.records : !b.locked]) &&
      length(google_storage_bucket.archive) == 0 &&
      length(google_logging_log_view_iam_member.investigator) == 3 &&
      google_project_iam_member.router[0].role == "roles/logging.bucketWriter" &&
      alltrue([for s in google_logging_folder_sink.copy : !s.intercept_children && s.include_children]) &&
      strcontains(google_logging_folder_sink.copy["audit"].filter, "example-ingest/logs/pf-audit") &&
      strcontains(google_logging_folder_sink.copy["audit"].filter, "cloudaudit.googleapis.com/data_access")
    )
    error_message = "Preserve independent searchable copies without altering source routing."
  }
}

run "optional_archive" {
  command = plan
  variables {
    archive = true
    retention = {
      security       = { searchDays = 80, totalDays = 400 }
      authentication = { searchDays = 90, totalDays = 365 }
      audit          = { searchDays = 365, totalDays = 2555 }
    }
  }
  assert {
    condition = (
      google_logging_project_bucket_config.records["security"].retention_days == 80 &&
      tonumber(google_storage_bucket.archive["security"].retention_policy[0].retention_period) == 400 * 86400 &&
      alltrue([for b in google_storage_bucket.archive : !b.retention_policy[0].is_locked && !b.force_destroy]) &&
      alltrue([for grant in google_storage_bucket_iam_member.archive : grant.role == "roles/storage.objectCreator"])
    )
    error_message = "Honor security retention separately and never lock an archive."
  }
}

run "connect_only" {
  command = plan
  variables {
    managed         = false
    billing_account = null
    security_folder = null
    supplied_destinations = {
      security       = { bucket = "security-events" }
      authentication = { bucket = "auth-events" }
      audit          = { bucket = "audit-events" }
    }
  }
  assert {
    condition = (
      length(google_logging_project_bucket_config.records) == 0 &&
      length(google_project_iam_member.router) == 0 &&
      length(google_logging_log_view_iam_member.investigator) == 0 &&
      length(google_logging_folder_sink.copy) == 3 &&
      endswith(google_logging_folder_sink.copy["audit"].destination, "/buckets/audit-events")
    )
    error_message = "Supplied mode must not manage any destination."
  }
}
