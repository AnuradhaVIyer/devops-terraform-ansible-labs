# --- 2. LOCALS: Read SSH Public Key from file path defined in variables.tf ---

locals {
  # Reads the content of the user-provided public key file
  ssh_public_key_content = file(var.ssh_public_key_path)
}

# --- 3. CORE INFRASTRUCTURE RESOURCES (Resource Group & VNet) ---

# Create resource Group
resource "azurerm_resource_group" "ansible-rg" {
  name     = "ansible-resource-group"
  location = var.location
}
# Create VNet
resource "azurerm_virtual_network" "ansible-vnet" {
  name                = "ansible-vnet"
  resource_group_name = azurerm_resource_group.ansible-rg.name
  location            = var.location
  address_space       = ["10.0.0.0/16"]
}
# --- 4. NEW SUBNET RESOURCES ---

# 4a. New Public Subnet for the Application VM
resource "azurerm_subnet" "new_public" {
  name                 = "snet-web-public"
  # FIX: Reference the resource being created, not a data source.
  resource_group_name  = azurerm_resource_group.ansible-rg.name
  virtual_network_name = azurerm_virtual_network.ansible-vnet.name
  address_prefixes     = ["10.0.1.0/24"] # Using a new range outside 10.0.0.0/24
}

# 4b. New Private Subnet for the Database (Delegated)
resource "azurerm_subnet" "new_private_db" {
  name                 = "snet-db-private"
  # FIX: Reference the resource being created, not a data source.
  resource_group_name  = azurerm_resource_group.ansible-rg.name
  virtual_network_name = azurerm_virtual_network.ansible-vnet.name
  address_prefixes     = ["10.0.2.0/24"] # Using a new range outside 10.0.0.0/24 and 10.0.1.0/24

  # CRITICAL: Delegation required for Azure MySQL Flexible Server private deployment
  delegation {
    name = "mysql-delegation"
    service_delegation {
      name    = "Microsoft.DBforMySQL/flexibleServers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

# --- 5. VIRTUAL MACHINE RESOURCES (IN PUBLIC SUBNET) ---

# 5a. Public IP Address for the VM
resource "azurerm_public_ip" "vm_pip" {
  name                = "pip-app-vm"
  location            = var.location
  # FIX: Reference the resource being created, not a data source.
  resource_group_name = azurerm_resource_group.ansible-rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# 5b. Network Security Group (NSG) for the VM (allowing SSH and specific outbound)
resource "azurerm_network_security_group" "vm_nsg" {
  name                = "nsg-app-vm"
  location            = var.location
  # FIX: Reference the resource being created, not a data source.
  resource_group_name = azurerm_resource_group.ansible-rg.name

  # INBOUND RULE 1: Allow SSH access (22)
  security_rule {
    name                       = "SSH_Inbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # OUTBOUND RULE 1 (New): Allow application to connect to the MySQL database (3306)
  security_rule {
    name                       = "Outbound_To_MySQL"
    priority                   = 110
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3306"
    source_address_prefix      = "*"
    # Destination is the database subnet (10.0.2.0/24)
    destination_address_prefix = azurerm_subnet.new_private_db.address_prefixes[0]
  }

  # OUTBOUND RULE 2 (New): Allow Internet access for package updates (HTTP/HTTPS)
  security_rule {
    name                       = "Outbound_To_Internet"
    priority                   = 120
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    # Allow 80 (HTTP) and 443 (HTTPS)
    destination_port_ranges    = ["80", "443"]
    source_address_prefix      = "*"
    # Use service tag for Internet access
    destination_address_prefix = "Internet"
  }
}

# 5c. Network Interface (NIC) for the VM
resource "azurerm_network_interface" "vm_nic" {
  name                = "nic-app-vm"
  location            = var.location
  # FIX: Reference the resource being created, not a data source.
  resource_group_name = azurerm_resource_group.ansible-rg.name

  ip_configuration {
    name                          = "ipconfig1"
    subnet_id                     = azurerm_subnet.new_public.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.vm_pip.id
  }
}

# 5d. Associate NSG to the NIC
resource "azurerm_network_interface_security_group_association" "vm_nic_nsg_assoc" {
  network_interface_id        = azurerm_network_interface.vm_nic.id
  network_security_group_id = azurerm_network_security_group.vm_nsg.id
}

# 5e. Ubuntu Linux Virtual Machine
resource "azurerm_linux_virtual_machine" "app_vm" {
  name                          = "ubuntu-app-vm"
  location                      = var.location
  # FIX: Reference the resource being created, not a data source.
  resource_group_name           = azurerm_resource_group.ansible-rg.name
  size                          = "Standard_B1s"
  admin_username                = var.vm_admin_username
  network_interface_ids         = [azurerm_network_interface.vm_nic.id]
  disable_password_authentication = true

  admin_ssh_key {
    username   = var.vm_admin_username
    public_key = local.ssh_public_key_content
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    caching            = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }
}


# --- 6. AZURE MYSQL FLEXIBLE SERVER RESOURCES (IN PRIVATE SUBNET) ---

# 6a. Private DNS Zone for the MySQL Server
resource "azurerm_private_dns_zone" "mysql_dns_zone" {
  name                = "private.mysql.database.azure.com"
  # FIX: Reference the resource being created, not a data source.
  resource_group_name = azurerm_resource_group.ansible-rg.name
}

# 6b. Link the Private DNS Zone to the VNet
resource "azurerm_private_dns_zone_virtual_network_link" "vnet_link" {
  name                = "vnetlink-${azurerm_virtual_network.ansible-vnet.name}" # FIX: Changed data. to azurerm_virtual_network.
  # FIX: Reference the resource being created, not a data source.
  resource_group_name   = azurerm_resource_group.ansible-rg.name
  private_dns_zone_name = azurerm_private_dns_zone.mysql_dns_zone.name
  # FIX: Reference the resource being created, not a data source.
  virtual_network_id    = azurerm_virtual_network.ansible-vnet.id
}

# 6c. MySQL Flexible Server
resource "azurerm_mysql_flexible_server" "db_server" {
  name                        = "mysql-flex-app-db-epic"
  location                    = var.location
  # FIX: Reference the resource being created, not a data source.
  resource_group_name         = azurerm_resource_group.ansible-rg.name
  sku_name                    = "B_Standard_B1ms" # Smallest size for testing
  administrator_login         = var.mysql_administrator_login
  administrator_password      = var.mysql_administrator_password
  #storage_mb                 = 20480 # Minimum storage size for Flexible Server is 20 GB.
  #geo_redundant_backup_enabled = false # Explicitly disabling geo-redundancy for dev environment.
  version                     = "8.0.21"

  # Configure private network deployment
  delegated_subnet_id         = azurerm_subnet.new_private_db.id
  private_dns_zone_id         = azurerm_private_dns_zone.mysql_dns_zone.id

  # Explicit dependency on the VNet Link to resolve 'VnetNotLinkedToPrivateDnsZone'
  depends_on                  = [azurerm_private_dns_zone_virtual_network_link.vnet_link]
}

# 6d. Initial Database Creation
resource "azurerm_mysql_flexible_database" "default_db" {
  name                = var.mysql_database_name
  server_name         = azurerm_mysql_flexible_server.db_server.name
  #server_id          = azurerm_mysql_flexible_server.db_server.id
  # FIX: Reference the resource being created, not a data source.
  resource_group_name = azurerm_resource_group.ansible-rg.name
  charset             = "utf8mb4"
  collation           = "utf8mb4_unicode_ci"
}
