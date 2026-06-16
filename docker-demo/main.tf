# ============================================================
# docker-demo/main.tf
# Version EQUIVALENTE para ejecutar LOCALMENTE en Docker.
#
# El script principal (../main.tf) crea una VM Linux con Apache
# en Azure. Aqui se reproduce el MISMO objetivo -un servidor web
# Apache accesible por el puerto 80- pero dentro de un contenedor
# Docker, para poder PROBARLO sin gastar creditos de la nube ni
# ensuciar la maquina (todo vive dentro de un contenedor).
# ============================================================

terraform {
  required_version = ">= 1.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0" # Bloqueo de version: a prueba de futuro
    }
  }
}

# Provider de Docker apuntando al motor local (Docker Desktop)
provider "docker" {
  host = "unix:///var/run/docker.sock"
}

# ------------------------------------------------------------
# Variables (equivalentes a las del script de Azure)
# ------------------------------------------------------------
variable "puerto_host" {
  description = "Puerto del equipo anfitrion que se abrira hacia el puerto 80 del contenedor."
  type        = string
  default     = "8080"
}

variable "imagen_apache" {
  description = "Imagen del servidor web Apache (equivale a la imagen Ubuntu Server)."
  type        = string
  default     = "httpd:2.4"
}

# ------------------------------------------------------------
# Imagen de Apache (Apache HTTP Server oficial)
# ------------------------------------------------------------
resource "docker_image" "apache" {
  name         = var.imagen_apache
  keep_locally = false
}

# ------------------------------------------------------------
# Contenedor "servidor de desarrollo" con Apache
# Equivale a la VM Linux: publica el puerto 80 (HTTP)
# ------------------------------------------------------------
resource "docker_container" "servidor_web" {
  name  = "techustart-dev"
  image = docker_image.apache.image_id

  ports {
    internal = 80              # Puerto 80 (HTTP) dentro del contenedor
    external = var.puerto_host # Puerto en tu equipo
  }

  # Pagina de inicio personalizada (demuestra que Apache funciona)
  upload {
    file    = "/usr/local/apache2/htdocs/index.html"
    content = <<-HTML
      <!DOCTYPE html>
      <html lang="es">
      <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>TechUStart - Servidor de desarrollo</title>
        <style>
          :root { --bg:#0f1115; --card:#171a21; --accent:#6c8cff; --text:#e7e9ee; --muted:#9aa3b2; --ok:#3ddc97; }
          * { box-sizing:border-box; margin:0; padding:0; }
          body {
            min-height:100vh; display:grid; place-items:center;
            font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Helvetica,Arial,sans-serif;
            background:radial-gradient(1200px 600px at 50% -10%, #1b2030, var(--bg));
            color:var(--text); padding:24px;
          }
          .card {
            width:100%; max-width:440px; background:var(--card);
            border:1px solid #232733; border-radius:18px; padding:40px 36px;
            box-shadow:0 20px 60px rgba(0,0,0,.45); text-align:center;
          }
          .badge {
            display:inline-flex; align-items:center; gap:8px; font-size:13px;
            color:var(--ok); background:rgba(61,220,151,.1); border:1px solid rgba(61,220,151,.25);
            padding:6px 14px; border-radius:999px; margin-bottom:24px; font-weight:500;
          }
          .dot { width:8px; height:8px; border-radius:50%; background:var(--ok); box-shadow:0 0 10px var(--ok); }
          h1 { font-size:26px; font-weight:650; letter-spacing:-.3px; margin-bottom:10px; }
          .accent { color:var(--accent); }
          p { color:var(--muted); font-size:15px; line-height:1.6; margin-bottom:28px; }
          .stack { display:flex; gap:8px; justify-content:center; flex-wrap:wrap; }
          .chip {
            font-size:12px; color:var(--text); background:#0f1218; border:1px solid #262b38;
            padding:7px 12px; border-radius:10px; font-family:ui-monospace,"Cascadia Code",Consolas,monospace;
          }
          footer { margin-top:28px; font-size:12px; color:#5b6473; }
        </style>
      </head>
      <body>
        <main class="card">
          <span class="badge"><span class="dot"></span> Servidor activo</span>
          <h1><span class="accent">TechUStart</span><br>Servidor de desarrollo</h1>
          <p>Apache desplegado con Terraform sobre Docker.<br>El acceso web por el puerto 80 funciona correctamente.</p>
          <div class="stack">
            <span class="chip">Terraform</span>
            <span class="chip">Docker</span>
            <span class="chip">Apache HTTP</span>
            <span class="chip">:80</span>
          </div>
          <footer>Infraestructura como Codigo &middot; TechUStart DevOps</footer>
        </main>
      </body>
      </html>
    HTML
  }
}

# ------------------------------------------------------------
# Output: URL local para acceder al servidor web (equivale a
# la salida de la IP publica del script de Azure)
# ------------------------------------------------------------
output "url_servidor_web" {
  description = "Direccion local para acceder al servidor Apache."
  value       = "http://localhost:${var.puerto_host}"
}
