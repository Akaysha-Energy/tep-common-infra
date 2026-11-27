#!/usr/bin/env bash
set -euo pipefail
RG="rg-akaysha-platform-network-nonprod"
VNET="vnet-akaysha-platform-hub-nonprod"
az account show --query '{name:name,id:id,tenant:tenantId}' -o json
az network vnet show -g "$RG" -n "$VNET" --query '{id:id,addressSpace:addressSpace.addressPrefixes}' -o json
az network vnet subnet list -g "$RG" --vnet-name "$VNET" -o json
az network vnet-gateway list -g "$RG" -o json
az network public-ip list -g "$RG" -o json
az network route-table list -g "$RG" -o json
az network nsg list -g "$RG" -o json
az resource list --resource-type Microsoft.Network/dnsResolvers -o json
