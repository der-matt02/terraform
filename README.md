# Terraform — Servidor de desarrollo TechUStart (Azure)

Práctica de **Infraestructura como Código (IaC)** con **Terraform** sobre
**Microsoft Azure**: levanta de forma automática una **VM Linux Ubuntu** que, al
arrancar, instala sola un **servidor web Apache** accesible por el puerto 80, de
forma segura y a prueba de actualizaciones del proveedor.

## ¿Qué hace el script?

Con un solo `terraform apply` crea:

- Grupo de recursos
- Red virtual + subred + IP pública
- Grupo de seguridad de red (NSG) que abre **únicamente el puerto 80**
- Interfaz de red
- Par de llaves SSH (generado por Terraform)
- VM Linux Ubuntu 22.04 que instala Apache vía `custom_data` (Base64)
- Salida (`output`) con la IP pública

## Estructura

```
.
├── main.tf            # Script principal de Terraform para Azure
├── variables.tf       # Variables: azure_region (eastus), tamano_vm (Standard_B1s)
├── docker-demo/
│   └── main.tf        # Versión equivalente probada en Docker (Apache local)
├── test.ps1           # 8 pruebas automatizadas
├── DOCUMENTACION.md   # Documentación completa paso a paso
└── .gitignore
```

## Uso

Requisitos: [Terraform](https://developer.hashicorp.com/terraform/install) y
[Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli).

```bash
az login
terraform init
terraform plan
terraform apply
```

La página por defecto de Apache quedará disponible en `http://<IP_PUBLICA>`
(la IP se imprime en el `output direccion_ip_publica`).

### Nota sobre Azure for Students

Algunas suscripciones restringen regiones y tamaños de VM. El script está
parametrizado, así que se puede ajustar **sin modificar el código**:

```bash
terraform apply -var="azure_region=centralus" -var="tamano_vm=Standard_D2s_v3"
```

## Limpieza

```bash
terraform destroy
```

> El estado de Terraform (`*.tfstate`) contiene la llave SSH privada y **no se
> versiona** (ver `.gitignore`).
