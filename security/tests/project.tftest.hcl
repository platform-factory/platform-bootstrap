mock_provider "google" {}

variables {
  security_project_id = "example-audit-private"
  security_folder     = "12345678"
  billing_account     = "AAAAAA-BBBBBB-CCCCCC"
}

run "supplied_target" {
  command = plan
  variables {
    managed         = false
    billing_account = null
    security_folder = null
  }
  assert {
    condition = (
      length(google_project.security) == 0 && length(google_project_service.apis) == 0 &&
      data.google_project.supplied[0].project_id == var.security_project_id
    )
    error_message = "Supplied mode must never manage the project or its APIs."
  }
}

run "refuse_takeover" {
  command = plan
  variables {
    managed = false
  }
  expect_failures = [data.google_project.supplied[0]]
}

run "refuse_no_billing" {
  command = plan
  variables {
    billing_account = null
  }
  expect_failures = [google_project.security[0]]
}

run "managed_target" {
  command = apply
  assert {
    condition = (
      length(google_project.security) == 1 &&
      google_project.security[0].deletion_policy == "PREVENT" &&
      !google_project.security[0].auto_create_network &&
      length(data.google_project.supplied) == 0 &&
      output.security_project == var.security_project_id
    )
    error_message = "Provision exactly one dedicated project with a stable ID and protected deletion."
  }
}

run "repeat_plan" {
  command = plan
  assert {
    condition = (
      length(google_project.security) == 1 &&
      output.security_project == run.managed_target.security_project &&
      output.security_project_number == run.managed_target.security_project_number
    )
    error_message = "The repeated plan changed the security project identity."
  }
}
