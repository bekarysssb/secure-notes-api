<#
 run-everything.ps1 - starts the whole SecureNotes platform and fills it with demo traffic.
 Usage (PowerShell):   .\scripts\run-everything.ps1            (add -NoBrowser to skip opening tabs)
 Needs: Docker Desktop running. Everything else is created automatically.
#>
param([switch]$NoBrowser)
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)
. "$PSScriptRoot\lib.ps1"

Step "1/6 Preflight"
docker version --format "{{.Server.Version}}" 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Docker is not running. Start Docker Desktop and retry." }
Ok "Docker is running"

if (-not (Test-Path ".env")) { New-Item -ItemType File -Path ".env" | Out-Null }
$envText = Get-Content ".env" -Raw
if ($null -eq $envText) { $envText = "" }
foreach ($name in @("KC_ADMIN_PASSWORD", "GRAFANA_ADMIN_PASSWORD", "BAO_ROOT_TOKEN")) {
    if ($envText -notmatch "(?m)^$name=") {
        Add-Content ".env" ("`n" + $name + "=" + [guid]::NewGuid().ToString("N"))
        Info "created $name in .env (random value, file is git-ignored)"
    }
}
if (-not (Test-Path "nginx\certs\server.crt") -or -not (Test-Path "nginx\certs\server.key")) {
    $openssl = (Get-Command openssl -ErrorAction SilentlyContinue).Source
    if (-not $openssl) { $openssl = "C:\Program Files\Git\usr\bin\openssl.exe" }
    if (-not (Test-Path $openssl)) { throw "No TLS certificate in nginx\certs and openssl not found (install Git for Windows)." }
    New-Item -ItemType Directory -Force -Path "nginx\certs" | Out-Null
    & $openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=localhost" `
        -keyout "nginx\certs\server.key" -out "nginx\certs\server.crt" 2>$null
    Ok "generated self-signed TLS certificate"
}

Step "2/6 Starting the stack (docker compose up -d --build)"
$prev = $ErrorActionPreference
$ErrorActionPreference = "Continue"
docker compose up -d --build
$composeExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($composeExit -ne 0) { throw "docker compose failed (exit $composeExit)" }

Step "3/6 Waiting for services"
Wait-For "API behind TLS proxy and WAF" { (curl.exe -k -s "$Base/") -match "SecureNotes API is running" }
Wait-For "Keycloak login" { $null -ne (Get-Token "demo" "demo-password-change-me") }

Step "4/6 Normal usage (authenticated user 'demo')"
$token = Get-Token "demo" "demo-password-change-me"
1..3 | ForEach-Object { $n = Post-Note $token ("demo note " + $_); Info ("created note " + $n.id) }
Ok "notes stored encrypted (AES-GCM, key comes from OpenBao)"
1..30 | ForEach-Object { Http-Code @("$Base/") | Out-Null }

Step "5/6 Hostile traffic for the dashboards (details: scripts\attack-web.ps1)"
1..5 | ForEach-Object { Http-Code @("$Base/notes") | Out-Null }
1..5 | ForEach-Object { Http-Code @("$Base/?q=<script>alert(1)</script>") | Out-Null }
1..5 | ForEach-Object { Http-Code @("$Base/notes", "-H", "Authorization: Bearer fake") | Out-Null }
Ok "401/403 events generated"

Step "6/6 Ready"
Write-Host ""
Write-Host "  API (TLS + WAF) : $Base/"
Write-Host "  Grafana         : http://localhost:3000   (user admin, password = GRAFANA_ADMIN_PASSWORD in .env)"
Write-Host "  OpenBao UI      : http://localhost:8200   (token = BAO_ROOT_TOKEN in .env)"
Write-Host "  Keycloak        : http://localhost:8080   (user admin, password = KC_ADMIN_PASSWORD in .env)"
Write-Host "  Pipeline        : https://github.com/bekarysssb/secure-notes-api/actions"
Write-Host ""
Write-Host "  Next: .\scripts\attack-web.ps1   (web hacking showcase)" -ForegroundColor Yellow
if (-not $NoBrowser) { Start-Process "http://localhost:3000"; Start-Process "http://localhost:8200" }
