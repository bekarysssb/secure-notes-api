# Shared helpers for the demo scripts. ASCII only (Windows PowerShell 5.1 safe).
$script:Base = "https://localhost:8443"
$script:Kc   = "http://localhost:8080"

function Step($msg)  { Write-Host ""; Write-Host "==> $msg" -ForegroundColor Cyan }
function Ok($msg)    { Write-Host "  [ OK ] $msg" -ForegroundColor Green }
function Bad($msg)   { Write-Host "  [FAIL] $msg" -ForegroundColor Red }
function Info($msg)  { Write-Host "  $msg" -ForegroundColor Gray }

function Get-Token($user, $pass) {
    $r = curl.exe -s -X POST "$script:Kc/realms/secure-notes/protocol/openid-connect/token" `
        -d "client_id=secure-notes-api" -d "client_secret=demo-client-secret-change-me" `
        -d "username=$user" -d "password=$pass" -d "grant_type=password"
    try { return (($r -join "") | ConvertFrom-Json).access_token } catch { return $null }
}

# Returns only the HTTP status code of a request through TLS proxy + WAF.
function Http-Code([string[]]$CurlArgs) {
    return (curl.exe -k -s -o NUL -w "%{http_code}" @CurlArgs)
}

function Post-Note($token, $text) {
    $tmp = [System.IO.Path]::GetTempFileName()
    Set-Content -Path $tmp -Value ('{"content":"' + $text + '"}') -Encoding ASCII
    $r = curl.exe -k -s -X POST "$script:Base/notes" -H "Authorization: Bearer $token" `
        -H "Content-Type: application/json" -d "@$tmp"
    Remove-Item $tmp -ErrorAction SilentlyContinue
    return (($r -join "") | ConvertFrom-Json)
}

function Wait-For($what, [scriptblock]$test, $tries = 90, $delay = 3) {
    for ($i = 1; $i -le $tries; $i++) {
        try { if (& $test) { Ok "$what is ready"; return } } catch { }
        Start-Sleep -Seconds $delay
    }
    throw "$what did not become ready in time"
}
