resource "random_id" "db_suffix" {
  byte_length = 3
}

resource "google_sql_database_instance" "db" {
  # Cloud SQL no deja reutilizar un nombre durante días tras borrarlo: sufijo aleatorio
  name                = "shortener-db-${random_id.db_suffix.hex}"
  database_version    = "POSTGRES_15"
  region              = var.region
  deletion_protection = false

  settings {
    tier              = "db-f1-micro" # el más pequeño: es un ejercicio
    edition           = "ENTERPRISE"
    availability_type = "ZONAL"
    disk_type         = "PD_HDD"
    disk_size         = 10

    backup_configuration {
      enabled = false
    }

    ip_configuration {
      # Sin redes autorizadas: solo se entra por el conector de Cloud SQL (IAM),
      # que es lo que usa Cloud Run.
      ipv4_enabled = true
      ssl_mode     = "ENCRYPTED_ONLY"
    }
  }

  depends_on = [google_project_service.apis]
}

resource "google_sql_database" "app" {
  name     = "shortener"
  instance = google_sql_database_instance.db.name
}

resource "google_sql_user" "app" {
  name     = "shortener"
  instance = google_sql_database_instance.db.name
  password = random_password.db.result
}
