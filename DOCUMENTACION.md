# Práctica: Primer Script en Terraform — Empresa TechUStart

**Asignatura:** Procesos de Software
**Tema:** Infraestructura como Código (IaC) con Terraform sobre Microsoft Azure
**Autor:** Mathew Baquero — Universidad de Las Américas (UDLA)

---

## 🎯 Objetivo del trabajo

Automatizar, con **Infraestructura como Código (Terraform)**, la creación de un
servidor de desarrollo en la nube para la empresa ficticia **TechUStart**: una
**Máquina Virtual (VM) Linux** que al encenderse instale sola un **servidor web
Apache** y permita el acceso por el puerto 80 (HTTP), de forma **segura** y
**a prueba de actualizaciones futuras** (bloqueando la versión del proveedor
para que el script no se rompa).

> **Nube usada:** Microsoft Azure (proveedor `azurerm`).
> **Resultado:** infraestructura **desplegada y funcionando de verdad** en Azure
> (suscripción *Azure for Students*), con el servidor Apache accesible desde una
> IP pública real.

---

## 🧩 Requisitos cumplidos

| # | Requisito del enunciado | Recurso / Bloque en el código |
|---|-------------------------|-------------------------------|
| 1 | Archivo de variables (`variables.tf`) con `azure_region` y `tamano_vm` | `variables.tf` (defaults `eastus` y `Standard_B1s`) |
| 2 | Bloqueo de versiones del proveedor (`~> 4.0`) | `terraform { required_providers { azurerm = "~> 4.0" } }` |
| 3 | Provider con bloque `features {}` | `provider "azurerm"` |
| 4 | Grupo de recursos | `azurerm_resource_group` |
| 5 | Red básica (VNet + Subred + IP pública) | `azurerm_virtual_network` + `azurerm_subnet` + `azurerm_public_ip` |
| 6 | Seguridad: abrir **únicamente** el puerto 80 | `azurerm_network_security_group` |
| 7 | Interfaz de red vinculada a subred + IP | `azurerm_network_interface` |
| 8 | VM Linux Ubuntu + credenciales SSH | `azurerm_linux_virtual_machine` (+ `tls_private_key`) |
| 9 | Instalación automática de Apache vía `custom_data` (Base64) | `custom_data = base64encode(...)` |
| 10 | Salida con la IP pública | `output "direccion_ip_publica"` |

---

## 🛠️ Desarrollo paso a paso (despliegue real en Azure)

### Paso 1 — Verificar la suscripción de Azure

Se inicia sesión en el **Portal de Azure** (https://portal.azure.com) con la
cuenta institucional y se comprueba que existe una suscripción activa
**Azure for Students** con rol *Owner*.

> 📷 **Imagen 1:** Portal de Azure → *Subscriptions*, mostrando la suscripción
> "Azure for Students" en estado *Active* y el rol *Owner*.

---

### Paso 2 — Instalar las herramientas

En el equipo (Windows) se instalan la **CLI de Azure (`az`)** y **Terraform**.
En este proyecto se usó `winget`:

```powershell
winget install --exact --id Microsoft.AzureCLI
winget install --exact --id Hashicorp.Terraform
```

Verificación de versiones:

```powershell
az version
terraform -version
```

> 📷 **Imagen 2:** Captura mostrando `terraform -version` (Terraform v1.x) y
> `az version` correctamente instalados.

---

### Paso 3 — Iniciar sesión en Azure

Autenticación desde la terminal (abre el navegador para el inicio de sesión):

```powershell
az login
```

Se selecciona la suscripción **Azure for Students**. Terraform usará
automáticamente estas credenciales (autenticación vía Azure CLI), por lo que
**no es necesario crear claves ni secretos adicionales**.

> 📷 **Imagen 3:** Terminal con `az login` exitoso, mostrando la suscripción
> "Azure for Students".

---

### Paso 4 — Crear el archivo de variables (`variables.tf`)

Definimos dos variables con valores por defecto, tal como pide el enunciado:

- `azure_region` → `"eastus"` (Este de EE. UU.)
- `tamano_vm` → `"Standard_B1s"` (tamaño económico / capa gratuita)

> 📷 **Imagen 4:** Contenido del archivo `variables.tf` en el editor.

**Código completo de `variables.tf`:**

```hcl
# ============================================================
# variables.tf
# Definicion de variables del proyecto TechUStart
# ============================================================

variable "azure_region" {
  description = "Region de Azure donde se desplegaran los recursos."
  type        = string
  default     = "eastus" # Este de EE. UU.
}

variable "tamano_vm" {
  description = "Tamano (SKU) de la Maquina Virtual. Standard_B1s pertenece a la capa gratuita."
  type        = string
  default     = "Standard_B1s" # Tamano economico / capa gratuita
}
```

---

### Paso 5 — Crear el archivo principal (`main.tf`)

Contiene, en orden: configuración de Terraform (bloqueo de versión `~> 4.0`),
provider con `features {}`, grupo de recursos, red (VNet, subred, IP pública),
NSG con la regla del puerto 80, interfaz de red, la generación de la llave SSH,
la VM Linux Ubuntu con `custom_data`, y el `output` de la IP pública.

> 📷 **Imagen 5:** Captura de la parte final de `main.tf` (VM Ubuntu, `custom_data`
> con Apache y el `output` de la IP pública). El archivo completo se incluye a
> continuación en texto, ya que es muy largo para una sola captura.

**Código completo de `main.tf`:**

```hcl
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
```

---

### Paso 6 — Inicializar Terraform

Descarga los proveedores `azurerm` y `tls`:

```powershell
terraform init
```

> 📷 **Imagen 6:** `terraform init` con el mensaje
> *"Terraform has been successfully initialized!"*.

---

### Paso 7 — Validar y revisar el plan

```powershell
terraform validate
terraform plan
```

`validate` confirma *"Success! The configuration is valid."* y `plan` muestra
**"Plan: 9 to add, 0 to change, 0 to destroy"** (los 9 recursos a crear).

> 📷 **Imagen 7:** Resumen de `terraform plan` mostrando *9 to add*.

---

### Paso 8 — Desplegar la infraestructura

```powershell
terraform apply -auto-approve
```

Resultado: **"Apply complete! Resources: 9 added"** y el `output` con la
**IP pública** asignada a la VM.

> 📷 **Imagen 8:** `terraform apply` finalizado (*Apply complete!*) mostrando el
> `output` `direccion_ip_publica`.

#### ⚠️ Nota sobre la suscripción Azure for Students (importante)

El código cumple el enunciado con sus valores por defecto (`eastus` y
`Standard_B1s`). Sin embargo, la suscripción **Azure for Students** de la
universidad impone dos restricciones que **no dependen del código**:

1. **Política de regiones permitidas:** solo deja desplegar en
   `northcentralus`, `westus3`, `mexicocentral`, `centralus`, `canadacentral`
   (la región `eastus` está bloqueada por política institucional).
2. **Restricción de SKU:** el tamaño `Standard_B1s` no está habilitado para esta
   suscripción (`NotAvailableForSubscription`).

Como **buena práctica de IaC**, esto se resuelve **sin modificar el código**:
las variables se sobrescriben en el momento del despliegue, gracias a que el
script las define como parámetros configurables:

```powershell
terraform apply -auto-approve `
  -var="azure_region=centralus" `
  -var="tamano_vm=Standard_D2s_v3"
```

> Esto demuestra justamente el valor de usar variables: el mismo script sirve
> para distintas regiones/tamaños sin tocar el `main.tf`.

---

### Paso 9 — Verificar los recursos en el Portal de Azure

En el portal, el grupo de recursos **`rg-techustart-dev`** contiene los recursos
desplegados:

| Recurso | Tipo |
|---------|------|
| `vm-techustart-dev` | Máquina Virtual |
| `nic-techustart` | Interfaz de red |
| `pip-techustart` | IP pública |
| `nsg-techustart` | Grupo de seguridad de red |
| `vnet-techustart` | Red virtual |
| `vm-techustart-dev_disk1_…` | Disco del sistema operativo |

> 📷 **Imagen 9:** Portal de Azure mostrando el grupo de recursos
> `rg-techustart-dev` con todos los recursos creados.

---

### Paso 10 — Probar el servidor web (Apache) en la IP pública

Se copia la IP pública del `output` y se abre en el navegador:

```
http://<IP_PUBLICA>
```

En este despliegue, la IP asignada fue **`52.242.240.222`**, y el servidor
respondió **HTTP 200** con la cabecera `Server: Apache/2.4.52 (Ubuntu)`,
mostrando la página por defecto **"Apache2 Ubuntu Default Page"**.

> 📷 **Imagen 10:** Navegador mostrando la página de Apache funcionando desde la
> IP pública real de la VM en Azure.

---

### Paso 11 — Destruir la infraestructura (limpieza)

Para evitar consumo de créditos, al terminar se elimina todo:

```powershell
terraform destroy -auto-approve `
  -var="azure_region=centralus" `
  -var="tamano_vm=Standard_D2s_v3"
```

> 📷 **Imagen 11:** `terraform destroy` finalizado (*Destroy complete!*).

---

## 🐳 Anexo: demo equivalente en Docker + pruebas automatizadas

Para poder **probar el ciclo completo end-to-end sin gastar créditos** (y como
respaldo de funcionamiento), se incluye una versión equivalente del servidor
desplegada con el **provider de Docker** (`docker-demo/main.tf`): un Apache
(`httpd:2.4`) publicado en `http://localhost:8080`.

Además, el script **`test.ps1`** ejecuta 8 pruebas automatizadas con aserciones
(formato, validación de ambos scripts, despliegue de la demo, contenedor arriba,
respuesta HTTP 200 con cabecera Apache, contenido correcto e idempotencia).

```powershell
.\test.ps1
```

Resultado: **8 PASS / 0 FAIL — "TODO CORRECTO - sin errores."**

> 📷 **Imagen 12:** `terraform validate` (Success) del script de Azure.
> 📷 **Imagen 13:** Navegador mostrando la demo en `http://localhost:8080`.
> 📷 **Imagen 14:** `test.ps1` mostrando los 8 tests en PASS y el resumen final.

---

## 📂 Archivos del proyecto

```
P3/
├── variables.tf            # Variables del script de Azure (region y tamaño de la VM)
├── main.tf                 # Script principal de Terraform para AZURE
├── docker-demo/
│   └── main.tf             # Versión equivalente probada en DOCKER (Apache local)
├── test.ps1                # Pruebas automatizadas (8 aserciones, todo en verde)
├── .gitignore              # Protege el estado y las llaves de subirse al repo
└── DOCUMENTACION.md        # Este documento
```

> **Nota de seguridad:** el archivo de estado de Terraform (`*.tfstate`) contiene
> la llave SSH privada generada, por lo que **no se incluye en el repositorio**
> (está excluido en `.gitignore`).

---

## ✅ Conclusión

Con este script se automatiza, con una sola ejecución, la creación de un servidor
de desarrollo completo en Azure (red, seguridad y VM) que se autoconfigura con
Apache. Se aplicaron buenas prácticas de Infraestructura como Código:

- **Bloqueo de versiones del proveedor** (`~> 4.0`) para que el código **no se
  rompa por actualizaciones futuras**.
- **Apertura mínima de puertos** (solo el 80) para mantener la seguridad.
- **Parametrización con variables**, que permitió desplegar en una región y
  tamaño distintos (exigidos por la suscripción de estudiante) **sin modificar
  el código**.
- **Generación automática de credenciales SSH** dentro de Terraform.

El despliegue se realizó **de forma real en Azure**, con el servidor Apache
accesible y respondiendo `HTTP 200` desde una IP pública.
