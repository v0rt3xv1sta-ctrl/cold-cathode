# gen-cert.ps1 — Windows equivalent of gen-cert.sh.
# Creates a self-signed cert for rec.net + *.rec.net, exports key+cert to ..\certs,
# and (when run elevated) installs it into the machine Trusted Root store so the
# Rec Room client accepts the local HTTPS server.
#
#   .\gen-cert.ps1
#
# Needs OpenSSL on PATH for the PEM export Node reads (key/crt). If you don't have
# OpenSSL, the simplest route is to run gen-cert.sh under WSL/Git-Bash.

$ErrorActionPreference = "Stop"
$certs = Join-Path (Split-Path $PSScriptRoot -Parent) "certs"
New-Item -ItemType Directory -Force -Path $certs | Out-Null

if (Get-Command openssl -ErrorAction SilentlyContinue) {
    & openssl req -x509 -nodes -newkey rsa:2048 `
        -keyout (Join-Path $certs "rec.net.key") `
        -out    (Join-Path $certs "rec.net.crt") `
        -days 3650 `
        -subj "/CN=rec.net/O=Cold Cathode Preservation" `
        -addext "subjectAltName=DNS:rec.net,DNS:*.rec.net" `
        -addext "basicConstraints=critical,CA:TRUE"
    Write-Host "Wrote rec.net.key / rec.net.crt to $certs" -ForegroundColor Green

    # Trust it (requires elevation). Ignore failure if not admin.
    try {
        Import-Certificate -FilePath (Join-Path $certs "rec.net.crt") `
            -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
        Write-Host "Installed into Trusted Root (LocalMachine)." -ForegroundColor Green
    } catch {
        Write-Warning "Could not install to Trusted Root — re-run as Administrator, or import rec.net.crt manually via certlm.msc."
    }
} else {
    throw "OpenSSL not found on PATH. Install it, or run tools/gen-cert.sh under WSL/Git-Bash."
}
