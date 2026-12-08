output "frontend_url" {
  description = "URL pública (va en ENTREGA.yaml)"
  value       = google_cloud_run_v2_service.frontend.uri
}

output "backend_url" {
  value = google_cloud_run_v2_service.backend.uri
}

output "project_id" {
  value = var.project_id
}
