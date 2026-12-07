resource "google_artifact_registry_repository" "images" {
  location      = var.region
  repository_id = "shortener"
  format        = "DOCKER"
  description   = "Imágenes del acortador de enlaces"

  depends_on = [google_project_service.apis]
}

locals {
  registry = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"

  # La etiqueta de cada imagen es un hash de su código: si el código cambia, se reconstruye
  # y Cloud Run despliega una revisión nueva; si no cambia, no se hace nada.
  services = {
    for svc in ["backend", "frontend"] : svc => {
      dir = "../app/${svc}" # relativo a terraform/ (working_dir del provisioner)
      hash = substr(sha1(join("", [
        for f in sort(fileset("${path.module}/../app/${svc}", "**")) :
        filesha1("${path.module}/../app/${svc}/${f}")
        if !strcontains(f, "__pycache__") && !startswith(f, "tests/") && !strcontains(f, ".pytest_cache")
      ])), 0, 12)
    }
  }

  images = { for svc, s in local.services : svc => "${local.registry}/${svc}:${s.hash}" }
}

# Construye y publica las imágenes con Cloud Build (no hace falta Docker local).
# Requiere `gcloud` autenticado en la máquina que corre `terraform apply`.
resource "terraform_data" "image" {
  for_each = local.services

  triggers_replace = [local.images[each.key]]

  # Rutas relativas y sin comillas: el mismo comando funciona en sh (Linux/macOS) y en cmd (Windows)
  provisioner "local-exec" {
    working_dir = path.module
    command = join(" ", [
      "gcloud builds submit ${each.value.dir}",
      "--project=${var.project_id}",
      "--region=${var.region}",
      "--config=cloudbuild.yaml",
      "--substitutions=_IMAGE=${local.images[each.key]}",
      "--service-account=${google_service_account.build.id}",
      "--quiet",
    ])
  }

  depends_on = [
    google_project_iam_member.build,
    google_artifact_registry_repository_iam_member.build_writer,
  ]
}
