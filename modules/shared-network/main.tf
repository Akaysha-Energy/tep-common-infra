resource "azurerm_resource_group" "hub" {
  name     = var.resource_group_name
  location = var.location
  lifecycle { prevent_destroy = true }
}
resource "azurerm_virtual_network" "hub" {
  name                = var.vnet_name
  location            = var.location
  resource_group_name = azurerm_resource_group.hub.name
  address_space       = [var.vnet_cidr]
  lifecycle { prevent_destroy = true }
}


resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.hub.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.gateway_subnet_cidr]

  default_outbound_access_enabled = false

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_public_ip" "gateway" {
  name                = var.public_ip_name
  location            = var.location
  resource_group_name = azurerm_resource_group.hub.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.public_ip_zones
  lifecycle { prevent_destroy = true }
}
resource "azurerm_virtual_network_gateway" "hub" {
  name                = var.vpn_gateway_name
  location            = var.location
  resource_group_name = azurerm_resource_group.hub.name
  type                = "Vpn"
  vpn_type            = "RouteBased"
  active_active       = false
  bgp_enabled         = false
  sku                 = var.vpn_gateway_sku
  ip_configuration {
    name                          = "default"
    public_ip_address_id          = azurerm_public_ip.gateway.id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = azurerm_subnet.gateway.id
  }
  lifecycle {
    prevent_destroy = true

    ignore_changes = [
      vpn_client_configuration,
      custom_route
    ]
  }
}
