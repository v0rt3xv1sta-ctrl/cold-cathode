# apply-hosts.ps1 — add or remove the Cold Cathode rec.net redirect.
# Run from an elevated (Administrator) PowerShell.
#
#   .\apply-hosts.ps1            # add the redirect (default 127.0.0.1)
#   .\apply-hosts.ps1 -Ip 192.168.1.50   # point at a server on the LAN
#   .\apply-hosts.ps1 -Remove    # remove it again
#
# The block is delimited by markers so removal is exact and re-running is safe.

param(
    [string]$Ip = "127.0.0.1",
    [switch]$Remove
)

$ErrorActionPreference = "Stop"
$hostsPath = "$env:WINDIR\System32\drivers\etc\hosts"
$startMark = "# >>> COLD CATHODE START >>>"
$endMark   = "# <<< COLD CATHODE END <<<"

# Verify we can write (i.e. running elevated).
try { [IO.File]::OpenWrite($hostsPath).Close() }
catch { throw "Cannot write $hostsPath. Re-run PowerShell as Administrator." }

$content = Get-Content $hostsPath -Raw

# Always strip any existing block first so the script is idempotent.
$pattern = [regex]::Escape($startMark) + "(?s).*?" + [regex]::Escape($endMark)
$content = [regex]::Replace($content, $pattern, "").TrimEnd() + "`r`n"

if (-not $Remove) {
    $subdomains = @(
        "rec.net","auth.rec.net","accounts.rec.net","api.rec.net","apim.rec.net",
        "rooms.rec.net","match.rec.net","discovery.rec.net","chat.rec.net",
        "lists.rec.net","clubs.rec.net","econ.rec.net","commerce.rec.net",
        "leaderboard.rec.net","notify.rec.net","datacollection.rec.net",
        "cdn.rec.net","img.rec.net","strings-cdn.rec.net","studiocdn.rec.net"
    )
    $block = @($startMark) + ($subdomains | ForEach-Object { "$Ip`t$_" }) + @($endMark)
    $content = $content.TrimEnd() + "`r`n" + ($block -join "`r`n") + "`r`n"
    Write-Host "Added rec.net redirect -> $Ip" -ForegroundColor Green
} else {
    Write-Host "Removed rec.net redirect." -ForegroundColor Yellow
}

Set-Content -Path $hostsPath -Value $content -Encoding ASCII
ipconfig /flushdns | Out-Null
Write-Host "DNS cache flushed."
