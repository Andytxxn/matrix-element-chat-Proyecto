# setup.ps1 - Despliegue automático de KiKiTalk (Matrix + Element + Admin + Dozzle)
$ErrorActionPreference = "Stop"

Write-Host "=== Asistente de despliegue: KiKiTalk (Matrix + Element) ===" -ForegroundColor Cyan

# 1. Verificar que Docker Desktop esté corriendo
docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Error: Docker Desktop no está corriendo. Ábrelo e intenta de nuevo." -ForegroundColor Red
    exit 1
}

# 2. Detectar IP local y elegir modo de despliegue
$ip = (Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -ne $null } | Select-Object -First 1).IPv4Address.IPAddress
$modo = Read-Host "¿Desplegar en red local (LAN/Wi-Fi) usando tu IP ($ip)? [S/n]"

if ($modo -eq "n" -or $modo -eq "N") {
    $matrixDomain = "matrix.localhost"
    $elementDomain = "chat.localhost"
}
else {
    $matrixDomain = "matrix.$ip.nip.io"
    $elementDomain = "chat.$ip.nip.io"
}

# 3. Crear o actualizar .env conservando contraseñas
$pgPass = $null; $logsUser = $null; $logsHash = $null
if (Test-Path ".env") {
    $envContent = Get-Content ".env"
    $pgPass   = ($envContent | Where-Object { $_ -match "^POSTGRES_PASSWORD=" }) -replace "^POSTGRES_PASSWORD=", ""
    $logsUser = ($envContent | Where-Object { $_ -match "^LOGS_USER=" }) -replace "^LOGS_USER=", ""
    $hashLine = $envContent | Where-Object { $_ -match "^LOGS_PASSWORD_HASH=" } | Select-Object -First 1
    if ($hashLine) { $logsHash = ($hashLine -replace "^LOGS_PASSWORD_HASH=", "").Trim("'") }
    Write-Host "Archivo .env detectado. Actualizando dominios y conservando contraseñas..." -ForegroundColor Cyan
}
if ([string]::IsNullOrWhiteSpace($pgPass)) {
    $pgPass = Read-Host "Ingresa una contraseña para PostgreSQL (Enter para usar 'supersecreto123')"
    if ([string]::IsNullOrWhiteSpace($pgPass)) { $pgPass = "supersecreto123" }
}
if ([string]::IsNullOrWhiteSpace($logsUser)) { $logsUser = "admin" }

# Contraseña del panel de logs (Dozzle). Caddy guarda solo su hash.
$logsPassNueva = $null
if ([string]::IsNullOrWhiteSpace($logsHash)) {
    $logsPassNueva = Read-Host "Contraseña para el panel de logs (Enter para generar una al azar)"
    if ([string]::IsNullOrWhiteSpace($logsPassNueva)) {
        $logsPassNueva = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 14 | ForEach-Object { [char]$_ })
    }
    $logsHash = (docker run --rm caddy:2-alpine caddy hash-password --plaintext "$logsPassNueva" | Select-Object -Last 1).Trim()
    if ($LASTEXITCODE -ne 0 -or -not $logsHash.StartsWith('$2')) {
        Write-Host "Error: no se pudo generar el hash de la contraseña de logs." -ForegroundColor Red
        exit 1
    }
}

# Se escribe sin BOM para que Docker Compose lea bien la primera línea.
$envText = @"
MATRIX_DOMAIN=$matrixDomain
ELEMENT_DOMAIN=$elementDomain
POSTGRES_PASSWORD=$pgPass
LOGS_USER=$logsUser
LOGS_PASSWORD_HASH='$logsHash'
"@
[System.IO.File]::WriteAllText((Join-Path (Get-Location) ".env"), $envText + "`n", (New-Object System.Text.UTF8Encoding $false))

# 4. Generar y configurar homeserver.yaml solo si es la primera vez
$primeraVez = -not (Test-Path "data/synapse/homeserver.yaml")
if ($primeraVez) {
    Write-Host "Primera ejecución detectada. Generando configuración de Synapse..." -ForegroundColor Yellow
    docker compose run --rm --no-deps -e SYNAPSE_SERVER_NAME=matrix.localhost -e SYNAPSE_REPORT_STATS=no synapse generate
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Error: no se pudo generar la configuración inicial de Synapse." -ForegroundColor Red
        exit 1
    }

    $yamlPath = "data/synapse/homeserver.yaml"
    $yaml = Get-Content $yamlPath -Raw

    # Reemplazar SQLite por PostgreSQL
    $pgBlock = @"
database:
  name: psycopg2
  args:
    user: synapse
    password: $pgPass
    database: synapse
    host: postgres
    cp_min: 5
    cp_max: 10
"@
    $yaml = [regex]::Replace($yaml, "(?ms)^database:\r?\n\s+name:\s+sqlite3.*?database:\s+[^\r\n]+", $pgBlock)

    # Habilitar registro de usuarios
    $yaml += "`nenable_registration: true`nenable_registration_without_verification: true`n"
    Set-Content $yamlPath $yaml -Encoding UTF8
    Write-Host "homeserver.yaml configurado con PostgreSQL y registro habilitado." -ForegroundColor Green
}

# 5. Abrir Firewall en Windows si es modo LAN y no existe la regla
if ($matrixDomain -ne "matrix.localhost") {
    $rule = Get-NetFirewallRule -DisplayName "Matrix Caddy" -ErrorAction SilentlyContinue
    if (-not $rule) {
        Write-Host "Creando regla de Firewall para puertos 80 y 443..." -ForegroundColor Yellow
        Start-Process powershell -Verb RunAs -Wait -ArgumentList '-Command "New-NetFirewallRule -DisplayName \"Matrix Caddy\" -Direction Inbound -LocalPort 80,443 -Protocol TCP -Action Allow"'
    }
}

# 6. Construir la imagen de Element (KiKiTalk) y levantar / recrear todos los contenedores
Write-Host "Construyendo y levantando servicios con Docker Compose..." -ForegroundColor Cyan
docker compose up -d --build --force-recreate
if ($LASTEXITCODE -ne 0) {
    Write-Host "Error: Docker Compose falló al construir o levantar los servicios." -ForegroundColor Red
    exit 1
}

# 7. Resumen de accesos
Write-Host "`n¡Plataforma desplegada con éxito!" -ForegroundColor Green
Write-Host "--------------------------------------------------"
Write-Host "  Chat (Element):     https://$elementDomain"
Write-Host "  Certificado (/cert): https://$elementDomain/cert"
Write-Host "  Panel Admin:        https://admin.$elementDomain"
Write-Host "    (Homeserver URL): https://$matrixDomain"
Write-Host "  Logs (Dozzle):      https://logs.$elementDomain  (usuario: $logsUser)"
Write-Host "--------------------------------------------------"

if ($logsPassNueva) {
    Write-Host "`nContraseña del panel de logs: $logsPassNueva" -ForegroundColor Yellow
    Write-Host "Guárdala: no se vuelve a mostrar (en .env solo queda su hash)."
}

if ($primeraVez) {
    Write-Host "`nTip: Para crear tu usuario administrador de Synapse Admin, ejecuta:" -ForegroundColor Yellow
    Write-Host "  docker compose exec synapse register_new_matrix_user http://localhost:8008 -c /data/homeserver.yaml"
}