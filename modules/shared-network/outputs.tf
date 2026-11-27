output "vnet_id" { value = azurerm_virtual_network.hub.id }
output "gateway_id" { value = azurerm_virtual_network_gateway.hub.id }
output "public_ip_id" { value = azurerm_public_ip.gateway.id }
