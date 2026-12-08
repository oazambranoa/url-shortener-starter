# --- Cuentas de servicio: cada servicio solo puede lo que necesita -------------

resource "google_service_account" "backend" {
  account_id   = "shortener-backend"
  display_name = "Backend del acortador"
  depends_on   = [google_project_service.apis]
}

resource "google_service_account" "frontend" {
  account_id   = "shortener-frontend"
  display_name = "Frontend del acortador"
  depends_on   = [google_project_service.apis]
}

resource "google_project_iam_member" "backend_sql" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = "serviceAccount:${google_service_account.backend.email}"
}

resource "google_secret_manager_secret_iam_member" "backend_db_password" {
  secret_id = google_secret_manager_secret.db_password.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.backend.email}"
}

resource "google_secret_manager_secret_iam_member" "backend_shared" {
  secret_id = google_secret_manager_secret.shared_secret.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.backend.email}"
}

resource "google_secret_manager_secret_iam_member" "frontend_shared" {
  secret_id = google_secret_manager_secret.shared_secret.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.frontend.email}"
}

# --- Acceso del evaluador (sección 5): exactamente estos dos roles ----------------

resource "google_project_iam_member" "evaluator" {
  for_each = toset([
    "roles/viewer",
    "roles/resourcemanager.projectDeleter",
  ])

  project = var.project_id
  role    = each.value
  member  = "user:${var.evaluator_email}"
}
