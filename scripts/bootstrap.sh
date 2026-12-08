#!/usr/bin/env bash
# Los ÚNICOS pasos manuales permitidos (sección 4 del README):
#   1. crear el proyecto y vincularle la facturación
#   2. crear el bucket del state de Terraform
# Uso: scripts/bootstrap.sh <PROJECT_ID> <BILLING_ACCOUNT_ID> [REGION]
set -euo pipefail

PROJECT_ID="${1:?Uso: $0 <PROJECT_ID> <BILLING_ACCOUNT_ID> [REGION]}"
BILLING="${2:?Falta el ID de la cuenta de facturación (gcloud billing accounts list)}"
REGION="${3:-us-central1}"
BUCKET="${PROJECT_ID}-tfstate"

gcloud projects create "$PROJECT_ID" --name="url-shortener"
gcloud billing projects link "$PROJECT_ID" --billing-account="$BILLING"
gcloud services enable storage.googleapis.com --project "$PROJECT_ID"

# Bucket privado y con versiones para el state
gcloud storage buckets create "gs://${BUCKET}" \
  --project "$PROJECT_ID" --location "$REGION" \
  --uniform-bucket-level-access --public-access-prevention
gcloud storage buckets update "gs://${BUCKET}" --versioning

echo
echo "Listo. Ahora:"
echo "  cd terraform"
echo "  terraform init -backend-config=\"bucket=${BUCKET}\""
echo "  terraform apply -var project_id=${PROJECT_ID}"
