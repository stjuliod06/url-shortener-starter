terraform {
  # 1.11+ por los atributos write-only (las contraseñas no quedan en el state)
  required_version = ">= 1.11"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.30, < 8.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.7"
    }
  }

  # El bucket se crea a mano (paso manual 2 del enunciado). Terraform no puede crear el
  # bucket que él mismo necesita para arrancar.
  backend "gcs" {
    bucket = "acortador-urls-sj-tfstate"
    prefix = "url-shortener"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
