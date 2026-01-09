# Contains all input variables for the project.

variable "location" {
  description = "The Azure region where all resources will be created."
  type        = string
  default     = "eastasia"
}

variable "vm_admin_username" {
  description = "The Administrator username for the Linux Virtual Machine."
  type        = string
  default     = "azureuser"
}

variable "mysql_administrator_login" {
  description = "The administrator username for the MySQL Flexible Server."
  type        = string
  default     = "epicdbadmin"
}

variable "mysql_administrator_password" {
  description = "The administrator password for the MySQL Flexible Server. Keep this secure."
  type        = string
  sensitive   = true
  default     = "MyPassword_123!"
}

variable "mysql_database_name" {
  description = "The name of the initial database to be created on the MySQL server."
  type        = string
  default     = "bookstore"
}

variable "ssh_public_key_path" {
  description = "The local path to the existing SSH public key file (e.g., ~/.ssh/id_rsa_azure.pub)."
  type        = string
  default     = "~/.ssh/id_rsa_azure.pub"
}