terraform {
  required_version = ">= 1.10.0"
  backend "gcs" {
    prefix = "management/gitops"
  }
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.42"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.2"
    }
  }
}
