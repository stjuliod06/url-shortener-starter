output "project_id" {
  value = var.project_id
}

output "frontend_url" {
  description = "Va en ENTREGA.yaml"
  value       = google_cloud_run_v2_service.frontend.uri
}

output "backend_url" {
  value = google_cloud_run_v2_service.backend.uri
}

output "db_instance" {
  value = google_sql_database_instance.main.name
}
