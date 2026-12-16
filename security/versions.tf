terraform {
  required_version = ">= 1.10.0"
  # Security supplies its own GCS state bucket. Never use a management prefix.
  backend "gcs" {
    prefix = "security/custody"
  }
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.42"
    }
  }
}

provider "google" {
  project = var.security_project_id
}
