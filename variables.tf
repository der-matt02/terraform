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
