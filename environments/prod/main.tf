# The common stack owns only the shared hub, gateway subnet, public IP and VPN gateway.
# VPN connections, gateway transit, spoke peerings, VPN clients and database
# access are deliberately excluded and remain administrator-managed.
module "shared_network" {
  source              = "../../modules/shared-network"
  location            = var.location
  resource_group_name = var.resource_group_name
  vnet_name           = var.vnet_name
  vnet_cidr           = var.vnet_cidr
  gateway_subnet_cidr = var.gateway_subnet_cidr
  public_ip_name      = var.public_ip_name
  vpn_gateway_name    = var.vpn_gateway_name
  vpn_gateway_sku     = var.vpn_gateway_sku
  public_ip_zones     = var.public_ip_zones
}
