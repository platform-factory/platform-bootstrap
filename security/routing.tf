variable "log_sources" {
  description = "Review one source folder, its projects and the security-owned event writer project. Null stages the empty custody project."
  type = object({
    folder         = string
    projects       = set(string)
    writer_project = string
    location       = string
  })
  default = null
  validation {
    condition = var.log_sources == null ? true : (
      can(regex("^[1-9][0-9]{4,18}$", var.log_sources.folder)) &&
      can(regex("^[a-z][a-z0-9-]+$", var.log_sources.location)) &&
      contains(var.log_sources.projects, var.log_sources.writer_project) &&
      !contains(var.log_sources.projects, var.security_project_id) &&
      alltrue([for p in var.log_sources.projects : can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", p))])
    )
    error_message = "Use a reviewed source folder containing the event writer project, excluding the destination."
  }
}

variable "retention" {
  description = "Synthetic defaults in days. Total includes searchable time. Only the routed security copy is affected."
  type        = map(object({ searchDays = number, totalDays = number }))
  default = {
    security       = { searchDays = 90, totalDays = 365 }
    authentication = { searchDays = 90, totalDays = 365 }
    audit          = { searchDays = 365, totalDays = 2555 }
  }
  validation {
    condition = (
      toset(keys(var.retention)) == toset(["security", "authentication", "audit"]) &&
      alltrue([for r in var.retention : (
        r.searchDays > 0 && r.totalDays >= r.searchDays && r.totalDays <= 3650 &&
        floor(r.searchDays) == r.searchDays && floor(r.totalDays) == r.totalDays
      )])
    )
    error_message = "Supply whole searchable and total days for all three categories."
  }
}

variable "archive" {
  type        = bool
  default     = false
  description = "Opt into an additional archive for each security category."
}

variable "supplied_destinations" {
  description = "Only existing destinations, named by the enterprise security owner."
  type        = map(object({ bucket = string, archive = optional(string) }))
  default     = {}
  validation {
    condition = var.managed || var.log_sources == null ? length(var.supplied_destinations) == 0 : (
      toset(keys(var.supplied_destinations)) == toset(keys(var.retention)) &&
      length(distinct([for d in var.supplied_destinations : d.bucket])) == 3 &&
      alltrue([for d in var.supplied_destinations :
        can(regex("^[a-z][a-z0-9_-]{1,98}[a-z0-9]$", d.bucket)) &&
        (var.archive ? can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", d.archive)) : d.archive == null)
      ])
    )
    error_message = "Supply distinct approved Logging bucket names and matching optional archive destinations."
  }
}

variable "investigator_group" {
  type        = string
  default     = null
  description = "Optional group allowed to view routed records in managed mode."
  validation {
    condition     = var.investigator_group == null || (var.managed && can(regex("^[a-z0-9_.+-]+@[a-z0-9.-]+[.][a-z]+$", var.investigator_group)))
    error_message = "Investigator grants must name a managed-mode security group."
  }
}

locals {
  # The source allowlist is independent of the platform management writer.
  routes = var.log_sources == null ? {} : var.retention
  owned  = var.managed ? local.routes : {}
  project_filter = var.log_sources == null ? "" : join(" OR ", [
    for p in sort(tolist(var.log_sources.projects)) : "logName:\"projects/${p}/logs/\""
  ])
  filters = var.log_sources == null ? {} : {
    security       = "log_id(\"cloudaudit.googleapis.com/policy\")"
    authentication = "log_id(\"cloudaudit.googleapis.com/data_access\") AND (protoPayload.serviceName=\"iamcredentials.googleapis.com\" OR protoPayload.serviceName=\"sts.googleapis.com\")"
    audit          = "log_id(\"cloudaudit.googleapis.com/activity\") OR log_id(\"cloudaudit.googleapis.com/system_event\") OR log_id(\"cloudaudit.googleapis.com/data_access\")"
  }
  selections = { for k, v in local.filters : k =>
    "((${local.project_filter}) AND (${v})) OR logName=\"projects/${var.log_sources.writer_project}/logs/pf-${k}\""
  }
}

resource "google_logging_project_bucket_config" "records" {
  for_each       = local.owned
  project        = local.project
  location       = var.log_sources.location
  bucket_id      = "pf-${each.key}"
  retention_days = var.archive ? each.value.searchDays : each.value.totalDays
  locked         = false
  depends_on     = [google_project_service.apis]
  lifecycle {
    prevent_destroy = true
  }
}

resource "google_logging_log_view_iam_member" "investigator" {
  for_each = var.investigator_group == null ? {} : local.owned
  parent   = "projects/${local.project}"
  location = var.log_sources.location
  bucket   = google_logging_project_bucket_config.records[each.key].bucket_id
  name     = "_AllLogs"
  member   = "group:${var.investigator_group}"
  role     = "roles/logging.viewAccessor"
}

resource "google_logging_folder_sink" "copy" {
  for_each           = local.routes
  folder             = var.log_sources.folder
  name               = "pf-${each.key}"
  include_children   = true
  intercept_children = false
  filter             = local.selections[each.key]
  destination = format("logging.googleapis.com/projects/%s/locations/%s/buckets/%s",
    local.project, var.log_sources.location,
    var.managed ? google_logging_project_bucket_config.records[each.key].bucket_id : var.supplied_destinations[each.key].bucket
  )
}

# Folder sinks can share a writer. Grant the append-only role once on the dedicated project.
resource "google_project_iam_member" "router" {
  count   = length(local.owned) > 0 ? 1 : 0
  project = local.project
  role    = "roles/logging.bucketWriter"
  member  = google_logging_folder_sink.copy["audit"].writer_identity
  lifecycle {
    precondition {
      condition     = length(distinct([for sink in google_logging_folder_sink.copy : sink.writer_identity])) == 1
      error_message = "Inspect unexpected writer separation before binding any identity."
    }
  }
}

resource "google_storage_bucket" "archive" {
  for_each                    = var.archive ? local.owned : {}
  project                     = local.project
  name                        = "${local.project}-pf-${each.key}"
  location                    = var.log_sources.location
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false
  depends_on                  = [google_project_service.apis]
  retention_policy {
    retention_period = each.value.totalDays * 86400
    is_locked        = false
  }
  lifecycle_rule {
    action {
      type = "Delete"
    }
    condition {
      age = each.value.totalDays
    }
  }
  lifecycle {
    prevent_destroy = true
  }
}

resource "google_logging_folder_sink" "archive" {
  for_each           = var.archive ? local.routes : {}
  folder             = var.log_sources.folder
  name               = "pf-archive-${each.key}"
  include_children   = true
  intercept_children = false
  filter             = local.selections[each.key]
  destination        = "storage.googleapis.com/${var.managed ? google_storage_bucket.archive[each.key].name : var.supplied_destinations[each.key].archive}"
}

resource "google_storage_bucket_iam_member" "archive" {
  for_each = var.archive ? local.owned : {}
  bucket   = google_storage_bucket.archive[each.key].name
  member   = google_logging_folder_sink.archive[each.key].writer_identity
  role     = "roles/storage.objectCreator"
}

output "writer_readback" {
  value = { for name, sink in merge(google_logging_folder_sink.copy, {
    for key, route in google_logging_folder_sink.archive : "archive-${key}" => route
    }) : name => {
    destination = sink.destination
    writer      = sink.writer_identity
  } }
}
