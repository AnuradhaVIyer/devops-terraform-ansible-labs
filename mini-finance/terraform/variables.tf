variable "subscription_id" {
  description = "Azure subscription id (optional - terraform can discover from az cli)"
  type        = string
  default     = ""
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastasia"
}

variable "resource_group_name" {
  description = "Resource group name"
  type        = string
  default     = "ansible-rg"
}

variable "vm_count" {
  description = "Number of VMs"
  type        = number
  default     = 1
}

# Roles mapped by index 0..3 (change if you want different distribution)
variable "roles" {
  type    = list(string)
  default = ["web", "web", "app", "db"]
  description = "Roles list — index corresponds to VM index 0..3"
}

variable "vm_size" {
  description = "VM size"
  type        = string
  default     = "Standard_B1ms"
}

variable "admin_user" {
  description = "Linux admin user"
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key_path" {
  description = "Path to your SSH public key (local path). Example: ~/.ssh/id_ed25519.pub"
  type        = string
  default     = "~/.ssh/id_rsa_azure.pub"
}

