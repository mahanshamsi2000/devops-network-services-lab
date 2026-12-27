#!/usr/bin/env bash
#==============================================================================
# test_https.sh - Inspect the HTTPS/TLS configuration of a remote website.
#
# Checks: (1) HTTPS request via curl, (2) certificate chain,
#         (3) negotiated TLS version and cipher, (4) certificate expiry.
# Also runs two negative tests (expired / self-signed) to prove that failures
# are detected.
#
# Usage:   ./test_https.sh [hostname]        (default: google.com)
# Output:  printed to the terminal and saved to https_test_report.txt
# Needs:   bash, curl, openssl, date
#==============================================================================
set -euo pipefail

TARGET="${1:-google.com}"
PORT=443
WARN_DAYS=30
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT="${SCRIPT_DIR}/https_test_report.txt"

check_tool() {
  command -v "$1" > /dev/null 2>&1 || { echo "ERROR: required tool '$1' is not installed." >&2; exit 1; }
}

section() { printf '\n==== %s ====\n' "$1"; }

# Days left until a certificate expires for host:port. Prints an integer.
days_left() {
  local host="$1" end_date end_epoch now_epoch
  end_date=$(echo | openssl s_client -servername "$host" -connect "${host}:${PORT}" 2> /dev/null \
    | openssl x509 -noout -enddate | cut -d= -f2)
  end_epoch=$(date -d "$end_date" +%s)
  now_epoch=$(date +%s)
  echo $(( (end_epoch - now_epoch) / 86400 ))
}

main() {
  check_tool curl
  check_tool openssl
  check_tool date

  echo "HTTPS test report"
  echo "Target:    ${TARGET}"
  echo "Generated: $(date '+%F %T %Z')"

  section "1. HTTPS request (curl)"
  # -s silent, -o discard body, -w print selected fields after the transfer
  curl -sS -o /dev/null --max-time 15 \
    -w 'HTTP status:    %{http_code}\nRemote IP:      %{remote_ip}\nTLS handshake:  %{time_appconnect}s\nTotal time:     %{time_total}s\nSSL verify:     %{ssl_verify_result} (0 = certificate verified OK)\n' \
    "https://${TARGET}"

  section "2. Certificate chain (openssl s_client)"
  local sclient
  sclient=$(echo | openssl s_client -servername "$TARGET" -connect "${TARGET}:${PORT}" -showcerts 2> /dev/null)
  echo "$sclient" | sed -n "/^Certificate chain/,/^---/p" || true
  echo "$sclient" | grep -E 'Verify return code' || true

  section "3. TLS version and cipher"
  echo "$sclient" | grep -E '^ *Protocol *:|^ *Cipher *:|^New, ' || true
  echo "Support check:"
  for v in tls1_2 tls1_3; do
    if echo | openssl s_client -"$v" -servername "$TARGET" -connect "${TARGET}:${PORT}" > /dev/null 2>&1; then
      echo "  ${v}: supported"
    else
      echo "  ${v}: NOT supported"
    fi
  done

  section "4. Certificate validity"
  echo | openssl s_client -servername "$TARGET" -connect "${TARGET}:${PORT}" 2> /dev/null \
    | openssl x509 -noout -subject -issuer -dates
  local left
  left=$(days_left "$TARGET")
  echo "Days until expiry: ${left}"
  if (( left < 0 )); then echo "STATUS: EXPIRED"
  elif (( left < WARN_DAYS )); then echo "STATUS: WARNING - expires in less than ${WARN_DAYS} days"
  else echo "STATUS: OK"; fi

  section "5. Negative tests (failures are EXPECTED here)"
  local site rc
  for site in expired.badssl.com self-signed.badssl.com; do
    rc=0
    curl -sS -o /dev/null --max-time 15 "https://${site}" 2> /dev/null || rc=$?
    # curl exit code 60 = certificate problem. Anything else is reported as-is.
    if [[ $rc -eq 60 ]]; then echo "${site}: certificate REJECTED as expected (curl exit 60)"
    elif [[ $rc -eq 0 ]]; then echo "${site}: unexpectedly ACCEPTED"
    else echo "${site}: failed with curl exit code ${rc}"; fi
  done
  echo "Same site with -k (verification disabled) returns: $(curl -sk -o /dev/null -w '%{http_code}' --max-time 15 https://expired.badssl.com || echo 'error')"
}

main 2>&1 | tee "$REPORT"
