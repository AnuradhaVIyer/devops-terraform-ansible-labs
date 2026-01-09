output "public_ips" {
  value = [for p in azurerm_public_ip.web : p.ip_address]
}
