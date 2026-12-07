# Los valores se generan con recursos *efímeros* y se escriben con atributos *write-only*
# (secret_data_wo, password_wo): Terraform los envía a Google pero NO los guarda en el state.
# Así ni el repositorio ni el state (que el evaluador puede leer con roles/viewer) los contienen.

ephemeral "random_password" "db" {
  length  = 32
  special = false
}

ephemeral "random_password" "shared" {
  length  = 40
  special = false
}

resource "google_secret_manager_secret" "db_password" {
  secret_id = "db-password"

  replication {
    auto {}
  }

  depends_on = [google_project_service.apis]
}

resource "google_secret_manager_secret_version" "db_password" {
  secret                 = google_secret_manager_secret.db_password.id
  secret_data_wo         = ephemeral.random_password.db.result
  secret_data_wo_version = var.secrets_version
}

resource "google_secret_manager_secret" "shared_secret" {
  secret_id = "shared-secret"

  replication {
    auto {}
  }

  depends_on = [google_project_service.apis]
}

resource "google_secret_manager_secret_version" "shared_secret" {
  secret                 = google_secret_manager_secret.shared_secret.id
  secret_data_wo         = ephemeral.random_password.shared.result
  secret_data_wo_version = var.secrets_version
}

# Acceso a cada secreto solo para quien lo usa (a nivel de secreto, no de proyecto)
resource "google_secret_manager_secret_iam_member" "backend_db_password" {
  secret_id = google_secret_manager_secret.db_password.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.backend.member
}

resource "google_secret_manager_secret_iam_member" "backend_shared_secret" {
  secret_id = google_secret_manager_secret.shared_secret.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.backend.member
}

resource "google_secret_manager_secret_iam_member" "frontend_shared_secret" {
  secret_id = google_secret_manager_secret.shared_secret.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.frontend.member
}
