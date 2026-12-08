terraform {
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # El bucket se pasa en `terraform init -backend-config="bucket=<BUCKET>"`
  # (se crea a mano antes, ver scripts/bootstrap.sh).
  backend "gcs" {
    prefix = "url-shortener/state"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
