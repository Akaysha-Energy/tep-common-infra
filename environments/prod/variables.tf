variable "location" {
  type    = string
  default = "australiaeast"
}
variable "resource_group_name" { type = string }
variable "vnet_name" { type = string }
variable "vnet_cidr" { type = string }
variable "gateway_subnet_cidr" { type = string }
variable "public_ip_name" { type = string }
variable "public_ip_zones" { type = list(string) }
variable "vpn_gateway_name" { type = string }
variable "vpn_gateway_sku" { type = string }
