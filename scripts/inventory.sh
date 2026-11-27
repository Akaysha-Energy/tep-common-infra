#!/usr/bin/env bash
# Read-only inventory. No Azure changes.
set -euo pipefail
command -v az >/dev/null || { echo 'Install Azure CLI' >&2; exit 1; }
az account show --query '{subscription:name,id:id,tenant:tenantId}' -o json
az network vnet list --query '[].{name:name,resourceGroup:resourceGroup,id:id,cidrs:addressSpace.addressPrefixes}' -o json
az network vnet-gateway list --query '[].{name:name,resourceGroup:resourceGroup,id:id,gatewayType:gatewayType}' -o json
az resource list --resource-type Microsoft.Network/dnsResolvers --query '[].{name:name,resourceGroup:resourceGroup,id:id}' -o json
az network route-table list --query '[].{name:name,resourceGroup:resourceGroup,id:id}' -o json
az network nsg list --query '[].{name:name,resourceGroup:resourceGroup,id:id}' -o json
