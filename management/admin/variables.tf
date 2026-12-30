variable "project_id" {
  type        = string
  description = "Dedicated management project."
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id)) && var.project_id != "platform-factory-ref"
    error_message = "Use an explicit management project ID distinct from the old reference project."
  }
}

# Keep the next three out of Git.
variable "folder_id" {
  type        = string
  description = "Numeric ID of the folder that holds every environment project."
  validation {
    condition     = can(regex("^[0-9]+$", var.folder_id))
    error_message = "Use digits only."
  }
}

variable "billing_account" {
  type        = string
  description = "Billing account that pays for the environment projects."
}

variable "owner_email" {
  type        = string
  description = "The person who may act as the deployer from their own machine."
}

variable "github_owner" {
  type        = string
  description = "GitHub organization that owns platform-bootstrap, in lowercase."
}

variable "github_owner_id" {
  type        = string
  description = "GitHub's number for that organization."
}

variable "bootstrap_repository_id" {
  type        = string
  description = "GitHub's number for the platform-bootstrap repository."
}

variable "github_login_disabled" {
  type        = bool
  nullable    = false
  description = "True switches off GitHub's login to the deployer. False if you deploy from GitHub."
}
