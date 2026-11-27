# Discovery only. These data sources do not take ownership of shared resources.
module "shared_hub" {
  source              = "../../modules/shared-hub"
  resource_group_name = var.hub_resource_group_name
  vnet_name           = var.hub_vnet_name
}
