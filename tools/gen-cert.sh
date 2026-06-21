#!/usr/bin/env bash
# Generate a self-signed TLS cert valid for rec.net and *.rec.net so one HTTPS
# listener can serve every subdomain. Outputs to ../certs/.
# Requires openssl. For Windows, use gen-cert.ps1 instead.
set -euo pipefail

DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$DIR/certs"
mkdir -p "$OUT"

openssl req -x509 -nodes -newkey rsa:2048 \
  -keyout "$OUT/rec.net.key" \
  -out "$OUT/rec.net.crt" \
  -days 3650 \
  -subj "/CN=rec.net/O=Cold Cathode Preservation" \
  -addext "subjectAltName=DNS:rec.net,DNS:*.rec.net" \
  -addext "basicConstraints=critical,CA:TRUE"

echo "Wrote:"
echo "  $OUT/rec.net.key"
echo "  $OUT/rec.net.crt"
echo
echo "On the Windows machine running the game, import rec.net.crt into"
echo "'Trusted Root Certification Authorities' (certlm.msc) so the client trusts it."
