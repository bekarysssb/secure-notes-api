<#
 attack-web.ps1 - showcase "web hacking": a set of real attacks against the running platform.
 Every attack must be stopped. Result table is printed at the end; watch Grafana while it runs.
 Usage (PowerShell):   .\scripts\attack-web.ps1
#>
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)
. "$PSScriptRoot\lib.ps1"

function B64Url($s) {
    [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($s)).TrimEnd('=').Replace('+', '-').Replace('/', '_')
}

Step "Preparing: victim (demo) stores a private note, attacker is user 'mallory'"
$victim = Get-Token "demo" "demo-password-change-me"
$mallory = Get-Token "mallory" "mallory-password-change-me"
if (-not $victim -or -not $mallory) { throw "Cannot get tokens - is the stack running? (.\scripts\run-everything.ps1)" }
$secretNote = Post-Note $victim "victim private data"
Info ("victim note id: " + $secretNote.id)

$forged = (B64Url '{"alg":"none","typ":"JWT"}') + "." +
          (B64Url '{"sub":"demo","iss":"http://localhost:8080/realms/secure-notes","azp":"secure-notes-api"}') + "."

$big = [System.IO.Path]::GetTempFileName()
Set-Content -Path $big -Value ('{"content":"' + ('A' * 100000) + '"}') -Encoding ASCII

$tests = @(
    @{ Name = "1  No token at all";                        Expect = "401"; Layer = "API (JWT)";
       Run = { Http-Code @("$Base/notes") } },
    @{ Name = "2  Forged JWT (alg=none)";                  Expect = "401"; Layer = "API (signature check)";
       Run = { Http-Code @("$Base/notes", "-H", "Authorization: Bearer $forged") } },
    @{ Name = "3  IDOR: mallory reads victim's note";      Expect = "403"; Layer = "API (owner check)";
       Run = { Http-Code @("$Base/notes/$($secretNote.id)", "-H", "Authorization: Bearer $mallory") } },
    @{ Name = "4  SQL injection in query string";          Expect = "403"; Layer = "WAF (CRS)";
       Run = { Http-Code @("$Base/notes?id=1'%20OR%20'1'='1", "-H", "Authorization: Bearer $mallory") } },
    @{ Name = "5  XSS payload in query string";            Expect = "403"; Layer = "WAF (CRS)";
       Run = { Http-Code @("$Base/?q=<script>alert(document.cookie)</script>") } },
    @{ Name = "6  Path traversal in query string";         Expect = "403"; Layer = "WAF (CRS)";
       Run = { Http-Code @("$Base/?file=../../../../etc/passwd") } },
    @{ Name = "7  100 KB request body (limit 64 KB)";      Expect = "413"; Layer = "nginx";
       Run = { Http-Code @("-X", "POST", "$Base/notes", "-H", "Authorization: Bearer $mallory", "-H", "Content-Type: application/json", "-d", "@$big") } },
    @{ Name = "8  Forbidden HTTP method (DELETE)";         Expect = "403"; Layer = "nginx";
       Run = { Http-Code @("-X", "DELETE", "$Base/notes/x", "-H", "Authorization: Bearer $mallory") } }
)

Step "Running attacks"
$failed = 0
foreach ($t in $tests) {
    $code = & $t.Run
    $line = ("{0,-42} expected {1}  got {2}  blocked by: {3}" -f $t.Name, $t.Expect, $code, $t.Layer)
    if ($code -eq $t.Expect) { Ok $line } else { Bad $line; $failed++ }
}

Step "9  Flood: 100 parallel requests (rate limit 10 r/s, burst 20)"
$codes = curl.exe -k -s -o NUL -w "%{http_code}`n" --parallel --parallel-max 50 "$Base/?n=[1-100]"
$n429 = ($codes | Where-Object { $_ -eq "429" }).Count
if ($n429 -gt 0) { Ok "$n429 of 100 requests were rejected with 429 (nginx rate limit)" } else { Bad "no 429 seen"; $failed++ }

Remove-Item $big -ErrorAction SilentlyContinue
Write-Host ""
if ($failed -eq 0) { Write-Host "All attacks were stopped. Now open Grafana: denied-requests panel and WAF logs." -ForegroundColor Green }
else { Write-Host "$failed check(s) did not behave as expected - see output above." -ForegroundColor Red }
