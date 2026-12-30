# Everything in main.tf existed before this file did. These lines tell Terraform to adopt it.
# The first plan must say "0 to change". Once applied they do nothing. A new installation keeps the
# lines for what was made by hand before this step, and deletes the lines for what does not exist yet.
locals {
  deployer_id = "serviceAccount:pf-deployer@${var.project_id}.iam.gserviceaccount.com"
  pool        = "projects/${var.project_id}/locations/global/workloadIdentityPools/pf-github"
}

data "google_project" "management" {
  project_id = var.project_id
}

import {
  to = google_service_account.deployer
  id = "${local.accounts}/pf-deployer@${var.project_id}.iam.gserviceaccount.com"
}

import {
  to = google_project_iam_custom_role.read_bindings
  id = "projects/${var.project_id}/roles/pfReadProjectBindings"
}

import {
  to = google_project_iam_member.deployer_reads
  id = "${var.project_id} projects/${var.project_id}/roles/pfReadProjectBindings ${local.deployer_id}"
}

import {
  for_each = local.deployer_roles
  to       = google_project_iam_member.deployer[each.key]
  id       = "${var.project_id} roles/${each.key} ${local.deployer_id}"
}

import {
  for_each = local.deployer_limited_roles
  to       = google_project_iam_member.deployer_limited[each.key]
  id       = "${var.project_id} roles/${each.key} ${local.deployer_id} ${each.value.title}"
}

import {
  for_each = local.deployer_accounts
  to       = google_service_account_iam_member.deployer[each.key]
  id       = "${local.accounts}/${each.key}@${var.project_id}.iam.gserviceaccount.com ${each.value} ${local.deployer_id}"
}

import {
  to = google_storage_bucket_iam_member.deployer_state
  id = "b/${var.project_id}-state roles/storage.objectAdmin ${local.deployer_id}"
}

import {
  to = google_service_account_iam_member.owner_acts_as_deployer
  id = "${local.accounts}/pf-deployer@${var.project_id}.iam.gserviceaccount.com roles/iam.serviceAccountTokenCreator user:${var.owner_email}"
}

import {
  to = google_iam_workload_identity_pool.github
  id = local.pool
}

import {
  to = google_iam_workload_identity_pool_provider.bootstrap
  id = "${local.pool}/providers/bootstrap"
}

import {
  to = google_service_account_iam_member.github_acts_as_deployer
  id = "${local.accounts}/pf-deployer@${var.project_id}.iam.gserviceaccount.com roles/iam.workloadIdentityUser principalSet://iam.googleapis.com/projects/${data.google_project.management.number}/locations/global/workloadIdentityPools/pf-github/attribute.repository_id/${var.bootstrap_repository_id}"
}

import {
  for_each = local.kcc_folder_roles
  to       = google_folder_iam_member.kcc[each.key]
  id       = "folders/${var.folder_id} roles/${each.key} ${local.kcc}"
}

import {
  to = google_project_iam_member.kcc_uses_services
  id = "${var.project_id} roles/serviceusage.serviceUsageConsumer ${local.kcc}"
}

import {
  to = google_billing_account_iam_member.kcc
  id = "${var.billing_account} roles/billing.user ${local.kcc}"
}
