variable "security_project_id" {
  description = "Stable security-owned project ID, fixed before the first plan."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.security_project_id))
    error_message = "Provide an explicit project ID."
  }
}

variable "managed" {
  description = "False connects to pre-provisioned destinations only."
  type        = bool
  default     = true
  nullable    = false
}

variable "security_folder" {
  type        = string
  description = "Security authority's folder for project creation."
  default     = null
}

variable "billing_account" {
  type        = string
  description = "Approved billing account for managed mode only."
  default     = null
  sensitive   = true
}

resource "google_project" "security" {
  count               = var.managed ? 1 : 0
  project_id          = var.security_project_id
  name                = var.security_project_id
  folder_id           = var.security_folder
  billing_account     = var.billing_account
  auto_create_network = false
  deletion_policy     = "PREVENT"
  lifecycle {
    prevent_destroy = true
    precondition {
      condition = (
        can(regex("^[1-9][0-9]{4,18}$", var.security_folder)) &&
        can(regex("^[A-Z0-9]{6}(-[A-Z0-9]{6}){2}$", var.billing_account))
      )
      error_message = "Managed mode requires a security folder and a billing account."
    }
  }
}

data "google_project" "supplied" {
  count      = var.managed ? 0 : 1
  project_id = var.security_project_id
  lifecycle {
    precondition {
      condition     = var.security_folder == null && var.billing_account == null
      error_message = "Do not configure project ownership in supplied mode."
    }
  }
}

locals {
  project = var.managed ? google_project.security[0].project_id : data.google_project.supplied[0].project_id
}

resource "google_project_service" "apis" {
  for_each           = var.managed ? toset(["logging.googleapis.com", "monitoring.googleapis.com", "storage.googleapis.com"]) : toset([])
  project            = local.project
  service            = each.value
  disable_on_destroy = false
}

output "security_project" {
  value = local.project
}

output "security_project_number" {
  description = "Compare to an independent inventory under security custody before routing."
  value       = var.managed ? google_project.security[0].number : data.google_project.supplied[0].number
}
