terraform {
  required_version = ">= 1.13.1, < 2.0.0"
  backend "gcs" {
    prefix = "ecommerce/dev"
  }
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "8.6.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
