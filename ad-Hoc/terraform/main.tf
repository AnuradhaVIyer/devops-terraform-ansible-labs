locals {
  # Map the count index to the VM role for meaningful naming
  vm_roles = {
    0 = "web"
    1 = "app"
    2 = "db"
  }
}

data "azurerm_virtual_network" "main" {
  name                = "ansible-control-host-vmVNET"
  resource_group_name = var.resource_group_name
}

resource "azurerm_subnet" "public" {
  name                 = "public-subnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = data.azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_subnet" "private" {
  name                 = "private-subnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = data.azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.2.0/24"]
}

# NSG for public subnet
resource "azurerm_network_security_group" "public_nsg" {
  name                = "public-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name

  security_rule {
    name                         = "allow-ssh"
    priority                     = 100
    direction                    = "Inbound"
    access                       = "Allow"
    protocol                     = "Tcp"
    source_port_range            = "*"
    destination_port_ranges      = ["22"]
    source_address_prefixes      = ["10.0.0.4/32"]
    destination_address_prefix   = "*"
  }

  security_rule {
    name                         = "allow-http"
    priority                     = 110
    direction                    = "Inbound"
    access                       = "Allow"
    protocol                     = "Tcp"
    source_port_range            = "*"
    destination_port_ranges      = ["80"]
    # FIX: Use plural list with wildcard for internet access
    source_address_prefix      = "Internet"
    destination_address_prefix   = "*"
  }

  security_rule {
    name                         = "allow-icmp"
    priority                     = 120
    direction                    = "Inbound"
    access                       = "Allow"
    protocol                     = "Icmp"
    source_port_range            = "*"
    destination_port_range       = "*"
    source_address_prefix        = "VirtualNetwork"
    destination_address_prefix   = "VirtualNetwork"
  }
}

# NSG for private subnet
resource "azurerm_network_security_group" "private_nsg" {
  name                = "private-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name

  security_rule {
    name                         = "allow-ssh"
    priority                     = 100
    direction                    = "Inbound"
    access                       = "Allow"
    protocol                     = "Tcp"
    source_port_range            = "*"
    destination_port_ranges      = ["22"]
    source_address_prefixes      = ["10.0.0.4/32"]
    destination_address_prefix   = "*"
  }

  security_rule {
    name                         = "allow-icmp"
    priority                     = 120
    direction                    = "Inbound"
    access                       = "Allow"
    protocol                     = "Icmp"
    source_port_range            = "*"
    destination_port_range       = "*"
    source_address_prefix        = "VirtualNetwork"
    destination_address_prefix   = "VirtualNetwork"
  }
}

resource "azurerm_subnet_network_security_group_association" "public_assoc" {
  subnet_id                 = azurerm_subnet.public.id
  network_security_group_id = azurerm_network_security_group.public_nsg.id
}

resource "azurerm_subnet_network_security_group_association" "private_assoc" {
  subnet_id                 = azurerm_subnet.private.id
  network_security_group_id = azurerm_network_security_group.private_nsg.id
}

# Public IP for the single web server (VM Index 0)
resource "azurerm_public_ip" "web" {
  count               = 1
  # Renamed to a meaningful name, e.g., web-01-pip
  name                = "web-01-pip"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# NICs + VMs (1 Web, 1 App, 1 DB = 3 total)
resource "azurerm_network_interface" "nic" {
  count               = 3
  # Renamed using the local map: web-01-nic, app-01-nic, db-01-nic
  name                = format("%s-01-nic", local.vm_roles[count.index])
  location            = var.location
  resource_group_name = var.resource_group_name

  ip_configuration {
    name                          = "internal"
    # Assigns index 0 to Public, indices 1 and 2 to Private
    subnet_id                     = count.index == 0 ? azurerm_subnet.public.id : azurerm_subnet.private.id
    private_ip_address_allocation = "Dynamic"

    # Only index 0 gets the Public IP (which is at index 0 of the public_ip resource list)
    public_ip_address_id          = count.index == 0 ? azurerm_public_ip.web[0].id : null
  }
}

resource "azurerm_linux_virtual_machine" "vm" {
  count               = 3
  # Renamed using the local map: web-01-vm, app-01-vm, db-01-vm
  name                = format("%s-01-vm", local.vm_roles[count.index])
  location            = var.location
  resource_group_name = var.resource_group_name
  network_interface_ids = [azurerm_network_interface.nic[count.index].id]
  size                = "Standard_B1s"
  admin_username      = var.admin_user
  disable_password_authentication = true

  admin_ssh_key {
    username   = var.admin_user
    public_key = file(var.ssh_public_key_path)
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }
}
