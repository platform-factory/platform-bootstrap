terraform {
  required_version = ">= 1.10.0"
  backend "gcs" {
    prefix = "management/core"
  }
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.42"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
