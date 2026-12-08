resource "google_artifact_registry_repository" "images" {
  repository_id = "shortener"
  location      = var.region
  format        = "DOCKER"
  depends_on    = [google_project_service.apis]
}

locals {
  registry = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"

  # Huella del código de cada servicio: si cambia, se reconstruye y se publica una imagen nueva
  source_hash = {
    for svc in ["backend", "frontend"] : svc => substr(sha1(join("", [
      for f in sort(fileset("${path.module}/../app/${svc}", "**")) :
      filesha1("${path.module}/../app/${svc}/${f}")
      if !startswith(f, "tests/") && !strcontains(f, "__pycache__")
    ])), 0, 12)
  }

  image = { for svc, h in local.source_hash : svc => "${local.registry}/${svc}:${h}" }
}

# Construye y publica las imágenes con Docker local (Terraform no tiene un recurso nativo para esto)
resource "terraform_data" "image" {
  for_each = local.image

  triggers_replace = [each.value]

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      gcloud auth configure-docker ${var.region}-docker.pkg.dev --quiet
      docker build -t ${each.value} ${path.module}/../app/${each.key}
      docker push ${each.value}
    EOT
  }

  depends_on = [google_artifact_registry_repository.images]
}
