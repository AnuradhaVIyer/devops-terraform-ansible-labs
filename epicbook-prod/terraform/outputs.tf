# Defines the information to be displayed after successful deployment.

output "vm_public_ip_address" {
  description = "The public IP address to SSH into the VM."
  value       = azurerm_public_ip.vm_pip.ip_address
}

output "vm_private_ip_address" {
  description = "The private IP address of the VM's network interface."
  value       = azurerm_network_interface.vm_nic.private_ip_address
}

output "mysql_server_dns_endpoint" {
  description = "The DNS endpoint (hostname) for the Azure MySQL Flexible Server."
  value       = azurerm_mysql_flexible_server.db_server.fqdn
}

output "vm_admin_username" {
  description = "The SSH/Admin username for the VM."
  value       = var.vm_admin_username
}

output "mysql_administrator_username" {
  description = "The administrator username for the MySQL server."
  value       = var.mysql_administrator_login
}
