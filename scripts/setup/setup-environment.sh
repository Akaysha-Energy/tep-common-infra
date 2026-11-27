#!/usr/bin/env bash
# Bootstrap state ONLY. Import/adoption requires a separate explicit step.
set -euo pipefail
ENV="${1:-dev}"
[[ "$ENV" == dev || "$ENV" == prod ]] || { echo 'Only dev is configured' >&2; exit 1; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SUB="$(az account show --query id -o tsv)"
[[ "$SUB" == "${EXPECTED_SUBSCRIPTION_ID:?Set EXPECTED_SUBSCRIPTION_ID}" ]] || { echo 'Wrong subscription' >&2; exit 1; }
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
cd "$ROOT/environments/$ENV"
terraform init -reconfigure -input=false \
  -backend-config="subscription_id=$SUB" \
  -backend-config="resource_group_name=$RG" \
  -backend-config="storage_account_name=$SA" \
  -backend-config="container_name=$CONTAINER" \
  -backend-config="key=$KEY" \
  -backend-config="use_azuread_auth=true"
terraform validate
printf 'Backend initialized. NO resources imported, created or applied by Terraform.\n'
printf 'Confirm existing resource ownership before running adopt-existing.sh.\n'
