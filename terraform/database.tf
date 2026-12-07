# Los nombres de instancia de Cloud SQL no se pueden reutilizar durante días tras borrarlas:
# el sufijo aleatorio permite hacer destroy + apply sin chocar.
resource "random_id" "db_suffix" {
  byte_length = 3
}

resource "google_sql_database_instance" "main" {
  name                = "shortener-db-${random_id.db_suffix.hex}"
  database_version    = "POSTGRES_15"
  region              = var.region
  deletion_protection = false

  settings {
    edition           = "ENTERPRISE"
    tier              = "db-f1-micro" # el más pequeño: es un ejercicio
    availability_type = "ZONAL"
    disk_size         = 10
    disk_autoresize   = false

    backup_configuration {
      enabled = false
    }

    # IP pública SIN redes autorizadas: nadie entra directo; el backend llega por el
    # conector de Cloud SQL de Cloud Run (IAM + túnel cifrado).
    ip_configuration {
      ipv4_enabled = true
    }
  }

  depends_on = [google_project_service.apis]
}

resource "google_sql_database" "shortener" {
  name     = "shortener"
  instance = google_sql_database_instance.main.name
}

resource "google_sql_user" "shortener" {
  name                = "shortener"
  instance            = google_sql_database_instance.main.name
  password_wo         = ephemeral.random_password.db.result
  password_wo_version = var.secrets_version
}
