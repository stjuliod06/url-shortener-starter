# ---------------------------------------------------------------- backend
resource "google_cloud_run_v2_service" "backend" {
  name                = "shortener-backend"
  location            = var.region
  deletion_protection = false
  ingress             = "INGRESS_TRAFFIC_ALL"

  # El backend es alcanzable por HTTPS, pero toda ruta salvo /health exige X-Shared-Secret:
  # sin él responde 401. Se desactiva el chequeo IAM de invocación en lugar de dar
  # roles/run.invoker a allUsers (que muchas organizaciones bloquean por política).
  invoker_iam_disabled = true

  template {
    service_account = google_service_account.backend.email

    scaling {
      min_instance_count = 0
      max_instance_count = 2
    }

    volumes {
      name = "cloudsql"
      cloud_sql_instance {
        instances = [google_sql_database_instance.main.connection_name]
      }
    }

    containers {
      image = local.images["backend"]

      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
        cpu_idle = true
      }

      env {
        name  = "DB_HOST"
        value = "/cloudsql/${google_sql_database_instance.main.connection_name}"
      }
      env {
        name  = "DB_NAME"
        value = google_sql_database.shortener.name
      }
      env {
        name  = "DB_USER"
        value = google_sql_user.shortener.name
      }
      env {
        name = "DB_PASSWORD"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.db_password.secret_id
            version = "latest"
          }
        }
      }
      env {
        name = "SHARED_SECRET"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.shared_secret.secret_id
            version = "latest"
          }
        }
      }

      volume_mounts {
        name       = "cloudsql"
        mount_path = "/cloudsql"
      }

      startup_probe {
        http_get {
          path = "/health"
        }
        initial_delay_seconds = 2
        period_seconds        = 5
        failure_threshold     = 10
      }
    }
  }

  depends_on = [
    terraform_data.image,
    google_project_iam_member.backend_sql,
    google_secret_manager_secret_version.db_password,
    google_secret_manager_secret_version.shared_secret,
    google_secret_manager_secret_iam_member.backend_db_password,
    google_secret_manager_secret_iam_member.backend_shared_secret,
  ]
}

# ---------------------------------------------------------------- frontend
resource "google_cloud_run_v2_service" "frontend" {
  name                 = "shortener-frontend"
  location             = var.region
  deletion_protection  = false
  ingress              = "INGRESS_TRAFFIC_ALL"
  invoker_iam_disabled = true # es la cara pública de la aplicación

  template {
    service_account = google_service_account.frontend.email

    scaling {
      min_instance_count = 0
      max_instance_count = 2
    }

    containers {
      image = local.images["frontend"]

      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
        cpu_idle = true
      }

      env {
        name  = "BACKEND_URL"
        value = google_cloud_run_v2_service.backend.uri
      }
      env {
        name = "SHARED_SECRET"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.shared_secret.secret_id
            version = "latest"
          }
        }
      }

      startup_probe {
        http_get {
          path = "/health"
        }
      }
    }
  }

  depends_on = [
    terraform_data.image,
    google_secret_manager_secret_version.shared_secret,
    google_secret_manager_secret_iam_member.frontend_shared_secret,
  ]
}
