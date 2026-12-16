variable "project_id" {
  type        = string
  description = "Expected management project ID. Reject a state bucket for a different project."
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.project_id)) && var.project_id != "platform-factory-ref"
    error_message = "Use an explicit management project ID distinct from the old reference project."
  }
}

variable "state_bucket" {
  type        = string
  description = "Bucket containing the core state. Use the same value as the GCS backend bucket."
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]+[a-z0-9]$", var.state_bucket))
    error_message = "Provide a bare GCS bucket name."
  }
}

variable "github_owner" {
  type        = string
  nullable    = false
  description = "Reviewed GitHub.com organization that owns platform-management."
  validation {
    condition = (
      can(regex("^[a-z]([a-z0-9-]{0,37}[a-z0-9])?$", var.github_owner)) &&
      !strcontains(var.github_owner, "--") &&
      var.github_owner != "platform-factory"
    )
    error_message = "Use a lowercase adopter organization name beginning with a letter. Upstream and URLs are not allowed."
  }
}

variable "management_revision" {
  type        = string
  nullable    = false
  description = "Independently reviewed commit of the adopter's platform-management repository."
  validation {
    condition     = can(regex("^[0-9a-f]{40}$", var.management_revision)) && !can(regex("^0{40}$", var.management_revision))
    error_message = "Supply the full 40-character lowercase commit SHA for platform-management."
  }
}

variable "auto_sync" {
  type        = bool
  nullable    = false
  description = "Opt in to syncing the pinned management source after verification."
  default     = false
}

data "terraform_remote_state" "core" {
  backend = "gcs"
  config = {
    bucket = var.state_bucket
    prefix = "management/core"
  }

  lifecycle {
    postcondition {
      condition = (
        self.outputs.project_id == var.project_id &&
        can(regex("^[a-z0-9.-]+[.]gke[.]goog$", self.outputs.cluster_dns_endpoint)) &&
        self.outputs.kcc_email == "pf-management-kcc@${var.project_id}.iam.gserviceaccount.com" &&
        self.outputs.installer_email == "pf-child-installer@${var.project_id}.iam.gserviceaccount.com"
      )
      error_message = "Core state does not match the expected management project, endpoint or controllers."
    }
  }
}

locals {
  core     = data.terraform_remote_state.core.outputs
  registry = "${local.core.region}-docker.pkg.dev/${var.project_id}"
}

provider "google" {
  project = var.project_id
}

# Keep the short-lived credential out of plan files and Terraform state.
ephemeral "google_client_config" "deployer" {}

provider "helm" {
  kubernetes = {
    host  = "https://${local.core.cluster_dns_endpoint}"
    token = ephemeral.google_client_config.deployer.access_token
  }
}

resource "helm_release" "argocd" {
  name             = "argo-cd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = "10.2.2"
  namespace        = "argocd"
  create_namespace = true
  wait             = true
  timeout          = 900

  values = [templatefile("${path.module}/argocd.yaml.tftpl", { registry = local.registry })]
  lifecycle { prevent_destroy = true }
}

# Wait for the Application CRD before sending its first instance to the API.
resource "helm_release" "root" {
  name      = "management-root"
  namespace = helm_release.argocd.namespace
  chart     = "${path.module}/charts/management-root"
  wait      = true
  timeout   = 300

  values = [yamlencode({
    githubOwner        = var.github_owner
    managementRevision = var.management_revision
    managementProject  = var.project_id
    kccEmail           = local.core.kcc_email
    installerEmail     = local.core.installer_email
    autoSync           = var.auto_sync
  })]
  lifecycle { prevent_destroy = true }
  depends_on = [helm_release.argocd]
}

output "root_application_name" {
  value = helm_release.root.name
}
