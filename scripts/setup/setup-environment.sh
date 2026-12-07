#!/usr/bin/env bash
# Bootstrap dedicated backend, Entra identity, scoped RBAC and GitHub OIDC. No infrastructure apply.
set -euo pipefail
ENV="${1:-dev}"
[[ "$ENV" == dev || "$ENV" == prod ]] || { echo 'Only dev is configured' >&2; exit 1; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SUB="$(az account show --query id -o tsv)"
[[ -n "$SUB" ]] || { echo 'No active Azure subscription. Run az login.' >&2; exit 1; }
# Optional independent safety check: provide EXPECTED_SUBSCRIPTION_ID from trusted environment configuration.
if [[ -n "${EXPECTED_SUBSCRIPTION_ID:-}" && "$SUB" != "$EXPECTED_SUBSCRIPTION_ID" ]]; then
  echo 'Wrong subscription' >&2; exit 1
fi
TENANT_ID="$(az account show --query tenantId -o tsv)"
[[ -n "$TENANT_ID" ]] || { echo 'Unable to resolve Azure tenant' >&2; exit 1; }
printf 'Using Azure subscription: %s\n' "$SUB"
RG="${TF_STATE_RG:-rg-tep-common-tfstate-$ENV}"
SA="${TF_STATE_SA:-sttepcommontf$ENV}"
CONTAINER="${TF_STATE_CONTAINER:-tfcommonstate}"
KEY="tep-common-infra/$ENV.tfstate"
[[ "$RG" == "rg-tep-common-tfstate-$ENV" && "$SA" == "sttepcommontf$ENV" && "$CONTAINER" == tfcommonstate ]] || { echo 'Unexpected backend names' >&2; exit 1; }
[[ "${CONFIRM_SETUP:-}" == setup-tep-common-infra-$ENV ]] || { echo 'Missing setup confirmation' >&2; exit 1; }
if [[ "$(az group exists --name "$RG")" != true ]]; then
  az group create --name "$RG" --location australiaeast >/dev/null
fi
if ! az storage account show -g "$RG" -n "$SA" >/dev/null 2>&1; then
  az storage account create -g "$RG" -n "$SA" -l australiaeast --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 --https-only true --allow-blob-public-access false >/dev/null
fi
if ! az storage container show --account-name "$SA" --name "$CONTAINER" --auth-mode login >/dev/null 2>&1; then
  az storage container create --account-name "$SA" --name "$CONTAINER" --auth-mode login >/dev/null
fi
# Dedicated Common Infra application + service principal (idempotent).
APP_NAME="tep-common-infra-$ENV"
APP_IDS="$(az ad app list --display-name "$APP_NAME" --query "[?displayName=='$APP_NAME'].appId" -o tsv)"
APP_COUNT="$(printf '%s\n' "$APP_IDS" | sed '/^$/d' | wc -l | tr -d ' ')"
[[ "$APP_COUNT" -le 1 ]] || { echo 'Multiple matching applications; stop' >&2; exit 1; }
if [[ "$APP_COUNT" == 0 ]]; then
  APP_ID="$(az ad app create --display-name "$APP_NAME" --query appId -o tsv)"
else
  APP_ID="$APP_IDS"
fi
SP_ID="$(az ad sp show --id "$APP_ID" --query id -o tsv 2>/dev/null || true)"
if [[ -z "$SP_ID" ]]; then
  SP_ID="$(az ad sp create --id "$APP_ID" --query id -o tsv)"
fi
[[ "$(az ad sp show --id "$APP_ID" --query displayName -o tsv)" == "$APP_NAME" ]] || { echo 'Service principal mismatch' >&2; exit 1; }

# Scope Azure permissions to the Common Infra hub RG and state container.
ensure_role() {
  local role="$1" scope="$2" existing
  existing="$(az role assignment list --assignee-object-id "$SP_ID" --all --query '[].{role:roleDefinitionName,scope:scope}' -o json)" || return 1
  if ! jq -e --arg r "$role" --arg s "$scope" 'any(.[]; .role==$r and (.scope|ascii_downcase)==($s|ascii_downcase))' <<< "$existing" >/dev/null; then
    az role assignment create --assignee-object-id "$SP_ID" --assignee-principal-type ServicePrincipal --role "$role" --scope "$scope" --only-show-errors >/dev/null
  fi
}

if [[ "$ENV" == "prod" ]]; then
  HUB_RG="${COMMON_HUB_RG:-rg-akaysha-platform-network-prod}"
  EXPECTED_HUB_RG="rg-akaysha-platform-network-prod"
else
  HUB_RG="${COMMON_HUB_RG:-rg-akaysha-platform-network-nonprod}"
  EXPECTED_HUB_RG="rg-akaysha-platform-network-nonprod"
fi

[[ "$HUB_RG" == "$EXPECTED_HUB_RG" ]] || {
  echo "Unexpected $ENV hub RG: $HUB_RG" >&2
  exit 1
}
[[ "$ENV" != prod || "${PROD_HUB_RG_APPROVED:-false}" == true ]] || { echo 'PROD hub RG must be approved first' >&2; exit 1; }

if [[ "$(az group exists --name "$HUB_RG")" != true ]]; then
  if [[ "$ENV" == "prod" ]]; then
    echo "PROD hub RG does not exist yet."
    echo "Terraform will create it during an approved apply."
  else
    echo "DEV hub RG missing." >&2
    exit 1
  fi
fi
if [[ "$(az group exists --name "$HUB_RG")" == true ]]; then
  ensure_role Contributor \
    "/subscriptions/$SUB/resourceGroups/$HUB_RG"
else
  echo "Hub RG does not exist."
  echo "Skipping hub RG Contributor assignment."
  echo "Approved deployment permissions are required before apply."
fi
ensure_role 'Storage Blob Data Contributor' "/subscriptions/$SUB/resourceGroups/$RG/providers/Microsoft.Storage/storageAccounts/$SA/blobServices/default/containers/$CONTAINER"

# Configure GitHub OIDC for the repository's actual immutable organization/repo IDs.
# Requires GitHub CLI authenticated with read access to repository metadata.
command -v gh >/dev/null || {
  echo 'Install and authenticate GitHub CLI for OIDC setup' >&2
  exit 1
}
ORG_ID="$(gh api orgs/Akaysha-Energy --jq .id)"
REPO_ID="$(gh api repos/Akaysha-Energy/tep-common-infra --jq .id)"
[[ "$ORG_ID" =~ ^[0-9]+$ && "$REPO_ID" =~ ^[0-9]+$ ]] || { echo 'Invalid GitHub IDs' >&2; exit 1; }
SUBJECT="repo:Akaysha-Energy@${ORG_ID}/tep-common-infra@${REPO_ID}:environment:${ENV}"
FICS="$(az ad app federated-credential list --id "$APP_ID" -o json)"
if ! jq -e --arg sub "$SUBJECT" 'any(.[]; .issuer=="https://token.actions.githubusercontent.com" and .subject==$sub and (.audiences|index("api://AzureADTokenExchange")))' <<< "$FICS" >/dev/null; then
  if jq -e --arg name "common-infra-$ENV" 'any(.[]; .name==$name)' <<< "$FICS" >/dev/null; then
    echo 'Federated credential name already used with different subject. Review manually.' >&2; exit 1
  fi
  FIC_JSON="$(jq -nc --arg n "common-infra-$ENV" --arg sub "$SUBJECT" '{name:$n,issuer:"https://token.actions.githubusercontent.com",subject:$sub,audiences:["api://AzureADTokenExchange"],description:"Common infrastructure GitHub Actions"}')"
  az ad app federated-credential create --id "$APP_ID" --parameters "$FIC_JSON" >/dev/null
fi
printf 'Common Infra %s identity: appId=%s servicePrincipalObjectId=%s\n' "$ENV" "$APP_ID" "$SP_ID"
printf '\nGitHub Actions environment variables to create in environment %s:\n' "$ENV"
printf '  AZURE_CLIENT_ID=%s\n' "$APP_ID"
printf '  AZURE_TENANT_ID=%s\n' "$TENANT_ID"
printf '  AZURE_SUBSCRIPTION_ID=%s\n' "$SUB"
printf '  TF_STATE_RESOURCE_GROUP=%s\n' "$RG"
printf '  TF_STATE_STORAGE_ACCOUNT=%s\n' "$SA"
printf '  TF_STATE_CONTAINER=%s\n' "$CONTAINER"
printf '  TF_STATE_KEY=%s\n' "$KEY"
printf 'Create these under GitHub repository Settings > Environments > %s > Environment variables.\n' "$ENV"
printf 'Use GitHub OIDC (id-token: write); do not create an Azure client secret.\n'
cd "$ROOT/environments/$ENV"
# Supply every backend parameter so Terraform never prompts interactively.
terraform init -reconfigure -input=false \
  -backend-config="subscription_id=$SUB" \
  -backend-config="resource_group_name=$RG" \
  -backend-config="storage_account_name=$SA" \
  -backend-config="container_name=$CONTAINER" \
  -backend-config="key=$KEY" \
  -backend-config="use_azuread_auth=true"
terraform validate
printf 'Backend initialized. NO resources imported, created or applied by Terraform.\n'
printf 'Do not re-import existing resources. Verify a no-change Terraform plan.\n'
