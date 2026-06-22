# test-connection.ps1 — run on the GAME machine before launching Rec Room.
# Confirms the redirect + server + TLS chain that "error code SUMMER" depends on,
# so you know the connection layer is good before you ever start the client.
#
#   .\test-connection.ps1                 # expects the local server
#   .\test-connection.ps1 -ExpectedIp 203.0.113.10   # a hosted server
#
# For each rec.net subdomain it reports:
#   RESOLVES -> which IP the name points at (should be your server, not a dead one)
#   TCP/443  -> can we open a socket
#   RESULT   -> OK (trusted) | UNTRUSTED (import the cert) | UNREACHABLE (redirect/port)

param(
    [string]$ExpectedIp = "127.0.0.1"
)

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$hosts = @(
    "rec.net","auth.rec.net","accounts.rec.net","api.rec.net","apim.rec.net",
    "rooms.rec.net","match.rec.net","discovery.rec.net","chat.rec.net",
    "lists.rec.net","clubs.rec.net","econ.rec.net","commerce.rec.net",
    "leaderboard.rec.net","notify.rec.net","datacollection.rec.net",
    "cdn.rec.net","img.rec.net","strings-cdn.rec.net","studiocdn.rec.net"
)

function Test-Tcp([string]$h, [int]$port) {
    try {
        $c = New-Object Net.Sockets.TcpClient
        $iar = $c.BeginConnect($h, $port, $null, $null)
        $ok = $iar.AsyncWaitHandle.WaitOne(3000, $false)
        if ($ok -and $c.Connected) { $c.Close(); return $true }
        $c.Close(); return $false
    } catch { return $false }
}

# Returns: "OK" (trusted), "UNTRUSTED" (reachable w/ validation off), "UNREACHABLE"
function Test-Https([string]$h) {
    # 1) strict validation
    [Net.ServicePointManager]::ServerCertificateValidationCallback = $null
    try { Invoke-WebRequest "https://$h/" -UseBasicParsing -TimeoutSec 5 | Out-Null; return "OK" }
    catch { if ($_.Exception.Response) { return "OK" } }  # any HTTP response => TLS trusted

    # 2) validation bypassed — reachable but cert not trusted?
    [Net.ServicePointManager]::ServerCertificateValidationCallback = { $true }
    try {
        try { Invoke-WebRequest "https://$h/" -UseBasicParsing -TimeoutSec 5 | Out-Null; return "UNTRUSTED" }
        catch { if ($_.Exception.Response) { return "UNTRUSTED" } }
    } finally { [Net.ServicePointManager]::ServerCertificateValidationCallback = $null }

    return "UNREACHABLE"
}

$bad = 0
"{0,-22} {1,-16} {2,-8} {3}" -f "HOST","RESOLVES","TCP/443","RESULT" | Write-Host
"-" * 60 | Write-Host
foreach ($h in $hosts) {
    $ip = try {
        ([Net.Dns]::GetHostAddresses($h) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1).IPAddressToString
    } catch { "FAIL" }

    $tcp = if (Test-Tcp $h 443) { "yes" } else { "no" }
    $res = Test-Https $h

    $color = switch ($res) { "OK" {"Green"} "UNTRUSTED" {"Yellow"} default {"Red"} }
    if ($res -ne "OK") { $bad++ }
    $note = if ($ip -ne $ExpectedIp -and $ip -ne "FAIL") { " <- not $ExpectedIp!" } else { "" }
    "{0,-22} {1,-16} {2,-8} {3}{4}" -f $h, $ip, $tcp, $res, $note | Write-Host -ForegroundColor $color
}

Write-Host ""
if ($bad -eq 0) {
    Write-Host "Connection layer looks good. If the game still shows SUMMER, the issue is" -ForegroundColor Green
    Write-Host "in the RESPONSES - watch the server console for [MISS] and check captures/requests.jsonl." -ForegroundColor Green
} else {
    Write-Host "$bad host(s) not OK:" -ForegroundColor Red
    Write-Host "  UNREACHABLE -> redirect not applied, server down, or port 80/443 blocked." -ForegroundColor Red
    Write-Host "  UNTRUSTED   -> import certs\rec.net.crt into Trusted Root (run gen-cert.ps1 elevated)." -ForegroundColor Yellow
    Write-Host "  wrong IP    -> the redirect points somewhere other than -ExpectedIp." -ForegroundColor Red
}
