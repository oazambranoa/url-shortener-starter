#!/usr/bin/env bash
# Despliegue completo de punta a punta (pensado para Cloud Shell, que ya trae gcloud, terraform y docker).
#
#   scripts/deploy.sh [PROJECT_ID] [BILLING_ACCOUNT_ID]
#
# - Si no das PROJECT_ID, inventa uno y lo recuerda en .deploy-project (re-ejecutar reutiliza el mismo).
# - Si no das BILLING_ACCOUNT_ID y tienes una sola cuenta de facturación abierta, usa esa.
# - Es seguro volver a correrlo: si algo falla a mitad, ejecútalo otra vez.
set -euo pipefail
cd "$(dirname "$0")/.."

REGION="us-central1"
STATE_FILE=".deploy-project"

if [[ -n "${1:-}" ]]; then
  PROJECT_ID="$1"
elif [[ -f "$STATE_FILE" ]]; then
  PROJECT_ID="$(cat "$STATE_FILE")"
else
  PROJECT_ID="sen-acortador-$(date +%m%d)-$((RANDOM % 9000 + 1000))"
fi
echo "$PROJECT_ID" > "$STATE_FILE"
BUCKET="${PROJECT_ID}-tfstate"

echo "==> Proyecto: $PROJECT_ID"

# --- Pasos manuales permitidos: proyecto + facturación + bucket del state -----------------
if ! gcloud projects describe "$PROJECT_ID" >/dev/null 2>&1; then
  BILLING="${2:-}"
  if [[ -z "$BILLING" ]]; then
    mapfile -t CUENTAS < <(gcloud billing accounts list --filter=open=true --format="value(name)")
    if [[ ${#CUENTAS[@]} -ne 1 ]]; then
      echo "Tienes ${#CUENTAS[@]} cuentas de facturación abiertas. Pasa una como segundo argumento:"
      gcloud billing accounts list
      exit 1
    fi
    BILLING="${CUENTAS[0]#billingAccounts/}"
  fi
  echo "==> Creando proyecto y vinculando facturación ($BILLING)"
  gcloud projects create "$PROJECT_ID" --name="url-shortener"
  gcloud billing projects link "$PROJECT_ID" --billing-account="$BILLING"
fi

gcloud config set project "$PROJECT_ID" >/dev/null
gcloud services enable storage.googleapis.com --project "$PROJECT_ID"

if ! gcloud storage buckets describe "gs://${BUCKET}" >/dev/null 2>&1; then
  echo "==> Creando bucket del state gs://${BUCKET}"
  gcloud storage buckets create "gs://${BUCKET}" \
    --project "$PROJECT_ID" --location "$REGION" \
    --uniform-bucket-level-access --public-access-prevention
  gcloud storage buckets update "gs://${BUCKET}" --versioning
fi

# --- Todo lo demás: Terraform ----------------------------------------------------------------
cd terraform
terraform init -input=false -reconfigure -backend-config="bucket=${BUCKET}"

# El primer apply puede fallar con 403 mientras se propagan las APIs recién habilitadas (README §4)
for intento in 1 2 3; do
  if terraform apply -input=false -auto-approve -var "project_id=${PROJECT_ID}"; then
    break
  fi
  if [[ $intento -eq 3 ]]; then
    echo "terraform apply falló 3 veces; revisa el error de arriba."
    exit 1
  fi
  echo "==> apply falló (intento $intento); espero 60 s a que se propaguen las APIs y reintento"
  sleep 60
done

FRONTEND_URL="$(terraform output -raw frontend_url)"
cd ..

# --- ENTREGA.yaml ----------------------------------------------------------------------------
sed -i -e "s|^project_id:.*|project_id: ${PROJECT_ID}|" -e "s|^frontend_url:.*|frontend_url: ${FRONTEND_URL}|" ENTREGA.yaml

# --- Comprobaciones rápidas ------------------------------------------------------------------
echo
echo "==> Roles del evaluador (deben ser exactamente viewer y projectDeleter):"
gcloud projects get-iam-policy "$PROJECT_ID" --flatten="bindings[].members" \
  --filter="bindings.members:vdrestrepot@unal.edu.co" --format="value(bindings.role)"
echo "==> /health del frontend: $(curl -s -o /dev/null -w '%{http_code}' "${FRONTEND_URL}/health")"

echo
echo "================================================================"
echo " LISTO"
echo " project_id:   ${PROJECT_ID}"
echo " frontend_url: ${FRONTEND_URL}"
echo "================================================================"
