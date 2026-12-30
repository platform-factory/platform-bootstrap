terraform {
  required_version = ">= 1.10.0"
  backend "gcs" {
    prefix = "management/admin"
  }
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.42"
    }
  }
}

# Billing permissions are read with a person's login, which needs a project to count against.
provider "google" {
  project               = var.project_id
  user_project_override = true
  billing_project       = var.project_id
}
