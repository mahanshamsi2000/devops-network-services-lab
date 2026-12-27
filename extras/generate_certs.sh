#!/usr/bin/env bash
#==============================================================================
# generate_certs.sh - Recreate the lab certificate (Q1.1) after cloning the repo.
#
# The private key (myapp.key) is deliberately NOT stored in Git. Run this script
# to generate a fresh key + self-signed certificate with SAN into
# scenario_1_SSL/certs/. Afterwards https_server.py (Q1.3) works unchanged.
#
# Usage:   extras/generate_certs.sh [--force]
# Needs:   bash, openssl
#==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CERT_DIR="${SCRIPT_DIR}/../scenario_1_SSL/certs"
KEY="${CERT_DIR}/myapp.key"
CRT="${CERT_DIR}/myapp.crt"

command -v openssl > /dev/null 2>&1 || { echo "ERROR: openssl is not installed." >&2; exit 1; }

if [[ -e "$KEY" && "${1:-}" != "--force" ]]; then
  echo "Key already exists: ${KEY}"
  echo "Refusing to overwrite it. Use --force to regenerate."
  exit 0
fi

mkdir -p "$CERT_DIR"
umask 077   # new files are readable only by the owner, from the first byte

openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout "$KEY" -out "$CRT" -days 365 \
  -subj "/C=IR/ST=Tehran/L=Tehran/O=MyCompany/CN=myapp.local" \
  -addext "subjectAltName=DNS:myapp.local,DNS:localhost,IP:127.0.0.1" 2> /dev/null

chmod 644 "$CRT"   # the certificate is public information
echo "Created:"
ls -l "$KEY" "$CRT"
openssl x509 -in "$CRT" -noout -subject -dates -ext subjectAltName
