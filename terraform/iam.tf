# ---------------------------------------------------------------- acceso del evaluador
# Exactamente estos dos roles (sección 5 del enunciado). Nada de secretAccessor.
resource "google_project_iam_member" "evaluator" {
  for_each = toset([
    "roles/viewer",
    "roles/resourcemanager.projectDeleter",
  ])

  project = var.project_id
  role    = each.value
  member  = "user:${var.evaluator_email}"

  depends_on = [google_project_service.apis]
}

# ---------------------------------------------------------------- cuentas de servicio
# Una cuenta por pieza, cada una con lo mínimo que necesita.
resource "google_service_account" "backend" {
  account_id   = "shortener-backend"
  display_name = "Cloud Run: backend del acortador"
  depends_on   = [google_project_service.apis]
}

resource "google_service_account" "frontend" {
  account_id   = "shortener-frontend"
  display_name = "Cloud Run: frontend del acortador"
  depends_on   = [google_project_service.apis]
}

resource "google_service_account" "build" {
  account_id   = "shortener-build"
  display_name = "Cloud Build: construye las imágenes"
  depends_on   = [google_project_service.apis]
}

# El backend se conecta a Cloud SQL
resource "google_project_iam_member" "backend_sql" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = google_service_account.backend.member
}

# Cloud Build: leer el código subido, escribir logs y publicar imágenes
resource "google_project_iam_member" "build" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/storage.objectViewer",
  ])

  project = var.project_id
  role    = each.value
  member  = google_service_account.build.member
}

resource "google_artifact_registry_repository_iam_member" "build_writer" {
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.build.member
}
