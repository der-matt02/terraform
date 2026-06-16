# ============================================================
# main.tf
# Empresa: TechUStart
# Objetivo: Levantar una Maquina Virtual (VM) Linux en Azure
#           con acceso web (Apache en el puerto 80) de forma
#           segura y a prueba de actualizaciones futuras.
# ============================================================

# ------------------------------------------------------------
# 1. Bloque de Configuracion de Terraform
#    Bloqueo de versiones del proveedor (a prueba de futuro)
# ------------------------------------------------------------
terraform {
  required_version = ">= 1.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0" # Acepta 4.x pero NO saltos a 5.x
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0" # Genera la llave SSH sin depender de archivos del equipo
    }
  }
}

# ------------------------------------------------------------
# 2. Proveedor (Provider)
#    Bloque features {} obligatorio para azurerm
# ------------------------------------------------------------
provider "azurerm" {
  features {}
}

# ------------------------------------------------------------
# 3. Grupo de Recursos
#    Contenedor logico que agrupa todos los recursos
# ------------------------------------------------------------
resource "azurerm_resource_group" "rg" {
  name     = "rg-techustart-dev"
  location = var.azure_region
}

# ------------------------------------------------------------
# 4. Red Basica: Red Virtual, Subred e IP Publica
# ------------------------------------------------------------
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-techustart"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

resource "azurerm_subnet" "subnet" {
  name                 = "subnet-techustart"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_public_ip" "public_ip" {
  name                = "pip-techustart"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# ------------------------------------------------------------
# 5. Grupo de Seguridad de Red (NSG)
#    Regla que abre UNICAMENTE el puerto 80 (HTTP) entrante
# ------------------------------------------------------------
resource "azurerm_network_security_group" "nsg" {
  name                = "nsg-techustart"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "Permitir-HTTP"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# ------------------------------------------------------------
# 6. Interfaz de Red (NIC)
#    Vincula la tarjeta de red de la VM a la subred y la IP publica
# ------------------------------------------------------------
resource "azurerm_network_interface" "nic" {
  name                = "nic-techustart"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "ipconfig-techustart"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.public_ip.id
  }
}

# Asociar el NSG a la interfaz de red
resource "azurerm_network_interface_security_group_association" "nic_nsg" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

# ------------------------------------------------------------
# 6.1 Credenciales SSH: se genera el par de llaves dentro de
#     Terraform (no depende de archivos del equipo del usuario)
# ------------------------------------------------------------
resource "tls_private_key" "ssh" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# ------------------------------------------------------------
# 7. Maquina Virtual Linux (Ubuntu Server)
#    - Usa la variable de tamano
#    - Credenciales SSH basicas
#    - custom_data: instala Apache automaticamente al arrancar
# ------------------------------------------------------------
resource "azurerm_linux_virtual_machine" "vm" {
  name                  = "vm-techustart-dev"
  location              = azurerm_resource_group.rg.location
  resource_group_name   = azurerm_resource_group.rg.name
  size                  = var.tamano_vm
  admin_username        = "azureuser"
  network_interface_ids = [azurerm_network_interface.nic.id]

  # Credenciales SSH basicas (llave generada por el recurso tls_private_key)
  admin_ssh_key {
    username   = "azureuser"
    public_key = tls_private_key.ssh.public_key_openssh
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  # Imagen de Ubuntu Server de Canonical
  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  # Automatizacion: script Bash codificado en Base64.
  # Al encender, la VM actualiza paquetes e instala Apache.
  custom_data = base64encode(<<-EOF
    #!/bin/bash
    sudo apt update && sudo apt install apache2 -y
  EOF
  )
}

# ------------------------------------------------------------
# 8. Output: imprime la IP publica asignada a la VM
# ------------------------------------------------------------
output "direccion_ip_publica" {
  description = "Direccion IP publica para acceder al servidor web Apache."
  value       = azurerm_public_ip.public_ip.ip_address
}

# Llave privada SSH para conectarse a la VM (sensible).
# Verla con: terraform output -raw llave_privada_ssh
output "llave_privada_ssh" {
  description = "Llave privada SSH generada para acceder a la VM."
  value       = tls_private_key.ssh.private_key_pem
  sensitive   = true
}
