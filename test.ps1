# ============================================================
# test.ps1 - Pruebas automatizadas del proyecto TechUStart
# Ejecuta Terraform DENTRO de Docker (no instala nada en el equipo)
# y valida el ciclo completo sin que haya ningun error.
# ============================================================

$ErrorActionPreference = "Stop"
$root      = "C:\dermatt\BackupC\ProcesosSoftware\P3"
$tfimg     = "hashicorp/terraform:latest"
$sock      = "//var/run/docker.sock:/var/run/docker.sock"
$url       = "http://localhost:8080"
$pass = 0; $fail = 0

function Test-Step($name, [scriptblock]$check) {
  Write-Host "`n[ TEST ] $name" -ForegroundColor Cyan
  try {
    & $check
    Write-Host "  PASS  $name" -ForegroundColor Green
    $script:pass++
  } catch {
    Write-Host "  FAIL  $name -> $($_.Exception.Message)" -ForegroundColor Red
    $script:fail++
  }
}

function TF-Azure  { param($cmdArgs) docker run --rm -v "${root}:/work" -w /work $tfimg @cmdArgs }
function TF-Docker { param($cmdArgs) docker run --rm -v "${root}\docker-demo:/work" -v $sock -w /work $tfimg @cmdArgs }

# --- 1. Formato correcto (ambos directorios) ---
Test-Step "terraform fmt -check (Azure)" {
  TF-Azure @("fmt","-check","-recursive") | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "Hay archivos sin formatear" }
}

# --- 2. Validacion del script de Azure ---
Test-Step "terraform validate (Azure)" {
  TF-Azure @("init","-input=false") | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "init fallo" }
  $out = TF-Azure @("validate") | Out-String
  if ($LASTEXITCODE -ne 0) { throw "validate fallo" }
  if ($out -notmatch "valid") { throw "no reporto configuracion valida" }
}

# --- 3. Validacion del script de Docker ---
Test-Step "terraform validate (Docker demo)" {
  TF-Docker @("init","-input=false") | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "init fallo" }
  $out = TF-Docker @("validate") | Out-String
  if ($LASTEXITCODE -ne 0) { throw "validate fallo" }
  if ($out -notmatch "valid") { throw "no reporto configuracion valida" }
}

# --- 4. Limpieza previa + despliegue ---
Test-Step "terraform apply (Docker demo)" {
  TF-Docker @("destroy","-auto-approve") | Out-Null
  $out = TF-Docker @("apply","-auto-approve") | Out-String
  if ($LASTEXITCODE -ne 0) { throw "apply fallo" }
  if ($out -notmatch "Apply complete") { throw "no completo el apply" }
}

# --- 5. El contenedor esta corriendo ---
Test-Step "Contenedor techustart-dev en ejecucion" {
  $st = docker ps --filter "name=techustart-dev" --format "{{.Status}}"
  if (-not $st) { throw "el contenedor no esta corriendo" }
  if ($st -notmatch "Up") { throw "estado inesperado: $st" }
}

# --- 6. HTTP 200 + cabecera Apache ---
Test-Step "Apache responde HTTP 200" {
  $r = $null
  for ($i=0; $i -lt 10; $i++) {
    try { $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 5; break }
    catch { Start-Sleep -Seconds 2 }
  }
  if (-not $r) { throw "sin respuesta del servidor" }
  if ($r.StatusCode -ne 200) { throw "codigo $($r.StatusCode)" }
  $server = [string]($r.Headers.Server -join " ")
  if ($server -notmatch "Apache") { throw "la cabecera Server no es Apache: $server" }
}

# --- 7. El contenido es la pagina de TechUStart ---
Test-Step "La pagina contiene el contenido esperado" {
  $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 5
  if ($r.Content -notmatch "TechUStart")      { throw "no contiene 'TechUStart'" }
  if ($r.Content -notmatch "Servidor activo") { throw "no contiene el badge de estado" }
}

# --- 8. Idempotencia: segundo apply sin cambios ---
Test-Step "Idempotencia (segundo apply sin cambios)" {
  $out = TF-Docker @("apply","-auto-approve") | Out-String
  if ($LASTEXITCODE -ne 0) { throw "segundo apply fallo" }
  if ($out -notmatch "0 added, 0 changed, 0 destroyed" -and $out -notmatch "No changes") {
    throw "el segundo apply genero cambios (no es idempotente)"
  }
}

# --- Resumen ---
Write-Host "`n============================================" -ForegroundColor Yellow
Write-Host (" RESULTADO:  {0} PASS  /  {1} FAIL" -f $pass, $fail) -ForegroundColor Yellow
Write-Host "============================================" -ForegroundColor Yellow
if ($fail -gt 0) { exit 1 } else { Write-Host "TODO CORRECTO - sin errores." -ForegroundColor Green; exit 0 }
