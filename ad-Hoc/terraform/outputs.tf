output "public_ips" {
  value = [for p in azurerm_public_ip.web : p.ip_address]
}

output "private_ips" {
  value = [for nic in azurerm_network_interface.nic : nic.private_ip_address]
}