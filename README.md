# TEP Common Infrastructure

Shared Azure hub networking, separate from Bazefield and Mosaic. Existing resources are already live. This repository supports **new deployment definitions** and **controlled adoption**, but deliberately does not auto-apply shared changes.

## Current DEV shared resources
- RG: `rg-akaysha-platform-network-nonprod`
- VNet: `vnet-akaysha-platform-hub-nonprod`, `10.0.0.0/16`
- GatewaySubnet: `10.0.0.0/27`
- Public IP: `pip-vpngw-akaysha-platform-nonprod`, Standard, Static, zones 1/2/3
- VPN gateway: `vpngw-akaysha-platform-nonprod`, VpnGw2AZ, RouteBased, BGP off, active-active off

## Not managed by this code
VPN connections, VPN client configuration, hub-spoke peerings, routing policies, database VPN access and DNS Private Resolver (none inventoried in shared RG). These are administrator-managed or deferred.

## Steps
1. Confirm the shared resources are not owned by any other Terraform state. Bazefield DEV state was checked, but **other platform states remain unverified**.
2. Copy `environments/dev/terraform.tfvars.example` to `terraform.tfvars` (gitignored).
3. From repository root, set `EXPECTED_SUBSCRIPTION_ID` and `CONFIRM_SETUP=setup-tep-common-infra-dev`; run `bash scripts/setup/setup-environment.sh dev` to bootstrap dedicated backend.
4. After documented ownership clearance, set `OWNERSHIP_VERIFIED=true CONFIRM_ADOPTION=adopt-existing-common-dev` and run `bash scripts/setup/adopt-existing.sh`. This changes Terraform state, not Azure resources.
5. Require a **no-change plan**. Any update/replacement/destroy is a stop condition, especially for the VPN gateway and Public IP.

Backend defaults: `rg-tep-common-tfstate`, `sttepcommontfdev` (must be globally available), `tfcommonstate`, `tep-common-infra/dev.tfstate`.

## Safety
Do not run Terraform apply on existing resources before import. Do not use `-migrate-state` from an application backend. Do not delete shared infrastructure to test cleanup. `prevent_destroy` protects all five resources but does not block updates or replacements that are proposed; inspect every plan.

## Environment isolation
- `environments/dev` and `environments/prod` use the same `modules/shared-network` code.
- Each environment has its own tfvars, backend storage account and state key.
- DEV backend defaults: `rg-tep-common-tfstate-dev` / `sttepcommontfdev` / `tfcommonstate` / `tep-common-infra/dev.tfstate`.
- PROD backend defaults: `rg-tep-common-tfstate-prod` / `sttepcommontfprod` / `tfcommonstate` / `tep-common-infra/prod.tfstate`. These are proposed names; verify availability.
- PROD resource names and CIDRs are intentionally placeholders. Never apply until approved.
- PROD requires GitHub environment reviewers before enabling an apply workflow. Currently GitHub Actions only validates.
- Existing-resource adoption is DEV-only until PROD inventory and ownership are verified.
