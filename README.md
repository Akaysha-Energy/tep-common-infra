# TEP Common Infrastructure

Shared Azure networking ownership for Bazefield and Mosaic. **Adoption-first**: this repository does not create, modify or destroy the existing shared hub until a separately reviewed migration is approved.

## Scope
- Existing shared hub VNet and VPN gateway
- Existing DNS Private Resolver (if present)
- Hub-side routing, peering and policies (after inventory and ownership migration)

Application VNets, AKS, ACR, PostgreSQL and application-side private endpoints remain in their respective repositories.

## Safe first steps
1. Run `scripts/inventory.sh` from an authenticated Azure CLI session to capture shared resource IDs.
2. Populate `environments/dev/terraform.tfvars` using the example, with verified resource group and hub VNet name.
3. Run `terraform -chdir=environments/dev init -backend=false`, `terraform -chdir=environments/dev validate`.
4. Run `terraform -chdir=environments/dev plan -var-file=terraform.tfvars`. This initial configuration uses read-only data sources and does **not** manage the shared hub.
5. Inspect existing Terraform state ownership in the current infrastructure repositories before any imports or state moves.

## Migration safety
Do not delete shared resource blocks from the old owner before migration. Do not run `terraform apply` on either repository until ownership is coordinated. Never import one Azure resource into two active states. Do not use `terraform init -migrate-state` with another application's state.

## Future phases
After verifying resource IDs, Terraform ownership, peering and routes, introduce resource blocks or import blocks in a separately reviewed PR and move ownership under change control. DEV apply is deliberately not implemented here.
