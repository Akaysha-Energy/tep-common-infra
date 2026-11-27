#!/usr/bin/env bash
# Explicit adoption into an EMPTY dedicated common state. Requires ownership clearance.
set -euo pipefail
[[ "${CONFIRM_ADOPTION:-}" == adopt-existing-common-dev ]] || { echo 'Explicit CONFIRM_ADOPTION required' >&2; exit 1; }
[[ "${OWNERSHIP_VERIFIED:-false}" == true ]] || { echo 'Verify no other Terraform state owns these resources first' >&2; exit 1; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENV="${1:-dev}"
[[ "$ENV" == dev ]] || { echo "Existing-resource adoption is DEV-only. PROD requires separate verified inventory." >&2; exit 1; }
cd "$ROOT/environments/$ENV"
SUB="$(az account show --query id -o tsv)"
[[ "$SUB" == "${EXPECTED_SUBSCRIPTION_ID:?Set EXPECTED_SUBSCRIPTION_ID}" ]] || exit 1
jq -e '.backend.config | .resource_group_name=="rg-tep-common-tfstate-dev" and .storage_account_name=="sttepcommontfdev" and .container_name=="tfcommonstate" and .key=="tep-common-infra/dev.tfstate"' .terraform/terraform.tfstate >/dev/null || { echo 'Wrong backend' >&2; exit 1; }
[[ -z "$(terraform state list)" ]] || { echo 'State is not empty. Stop.' >&2; exit 1; }
BASE="/subscriptions/$SUB/resourceGroups/rg-akaysha-platform-network-nonprod"
terraform import -var-file=terraform.tfvars module.shared_network.azurerm_resource_group.hub "$BASE"
terraform import -var-file=terraform.tfvars module.shared_network.azurerm_virtual_network.hub "$BASE/providers/Microsoft.Network/virtualNetworks/vnet-akaysha-platform-hub-nonprod"
terraform import -var-file=terraform.tfvars module.shared_network.azurerm_subnet.gateway "$BASE/providers/Microsoft.Network/virtualNetworks/vnet-akaysha-platform-hub-nonprod/subnets/GatewaySubnet"
terraform import -var-file=terraform.tfvars module.shared_network.azurerm_public_ip.gateway "$BASE/providers/Microsoft.Network/publicIPAddresses/pip-vpngw-akaysha-platform-nonprod"
terraform import -var-file=terraform.tfvars module.shared_network.azurerm_virtual_network_gateway.hub "$BASE/providers/Microsoft.Network/virtualNetworkGateways/vpngw-akaysha-platform-nonprod"
terraform plan -var-file=terraform.tfvars -out=adoption-review.tfplan
terraform show -json adoption-review.tfplan | jq -e '[.resource_changes[]? | select(.mode=="managed") | select(.change.actions != ["no-op"])] | length == 0' >/dev/null || { echo 'STOP: Drift found. Do not apply.' >&2; exit 1; }
echo 'Adoption complete; no changes proposed. Do not apply shared changes without review.'
