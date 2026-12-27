#!/usr/bin/env bash
#==============================================================================
# sniff_http_vs_https.sh - Show that HTTP leaks credentials and HTTPS does not.
#
# Starts a plain HTTP server (8081) and our HTTPS server (8443) on localhost,
# sends the same fake login to both, captures the loopback traffic with tcpdump
# and counts how often the fake password is visible in each capture.
#
# Usage:   extras/sniff_http_vs_https.sh        (asks for sudo for tcpdump)
# Needs:   bash, curl, python3, tcpdump, sudo
# Output:  extras/http_vs_https_capture.txt
#==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SSL_DIR="${SCRIPT_DIR}/../scenario_1_SSL"
OUT="${SCRIPT_DIR}/http_vs_https_capture.txt"
SECRET='DemoPassw0rd'          # fake password, for demonstration only
WORK="$(mktemp -d)"
PIDS=()

for t in curl python3 tcpdump sudo; do
  command -v "$t" > /dev/null 2>&1 || { echo "ERROR: '$t' is required." >&2; exit 1; }
done
[[ -f "${SSL_DIR}/certs/myapp.key" ]] || { echo "ERROR: run extras/generate_certs.sh first." >&2; exit 1; }

cleanup() {
  for p in "${PIDS[@]:-}"; do
    if [[ -n "$p" ]]; then kill "$p" 2> /dev/null || true; fi
  done
  sudo pkill -f "tcpdump -i lo -l -A" 2> /dev/null || true
  rm -rf "$WORK"
}
trap cleanup EXIT

sudo -v   # ask for the password once, up front

# 1) servers (HTTP server runs in an empty temp dir so nothing is published)
( cd "$WORK" && exec python3 -m http.server 8081 --bind 127.0.0.1 > /dev/null 2>&1 ) &
PIDS+=("$!")
python3 "${SSL_DIR}/https_server.py" --port 8443 > /dev/null 2>&1 &
PIDS+=("$!")
sleep 1

capture() {   # capture <label> <port> <url> [curl args...]
  local label="$1" port="$2" url="$3"; shift 3
  local pcap_txt="${WORK}/${label}.txt"
  # The redirect is opened by this (unprivileged) shell on purpose: the file lives in our
  # own mktemp directory, so sudo is only needed for tcpdump itself.
  # shellcheck disable=SC2024
  sudo tcpdump -i lo -l -A -nn "tcp port ${port}" > "$pcap_txt" 2> /dev/null &
  local tp=$!
  sleep 1
  curl -s -o /dev/null --max-time 5 "$@" -d "username=alice&password=${SECRET}" "$url" || true
  sleep 1
  sudo kill "$tp" 2> /dev/null || true
  wait "$tp" 2> /dev/null || true
  echo "$pcap_txt"
}

HTTP_CAP=$(capture http 8081 "http://127.0.0.1:8081/login")
HTTPS_CAP=$(capture https 8443 "https://localhost:8443/login" --cacert "${SSL_DIR}/certs/myapp.crt")

http_hits=$(grep -c "$SECRET" "$HTTP_CAP" || true)
https_hits=$(grep -c "$SECRET" "$HTTPS_CAP" || true)

{
  echo "HTTP vs HTTPS capture on loopback   ($(date '+%F %T'))"
  echo "Request sent to both: POST username=alice&password=${SECRET} (fake credentials)"
  echo
  echo "=== HTTP (port 8081): lines of the capture containing the password: ${http_hits} ==="
  grep -E 'POST|Host:|Content-Type|username=' "$HTTP_CAP" | head -8 || true
  echo
  echo "=== HTTPS (port 8443): lines of the capture containing the password: ${https_hits} ==="
  echo "Readable text in the capture (first lines), mostly the unencrypted TLS handshake metadata:"
  grep -a -E 'localhost|myapp' "$HTTPS_CAP" | head -3 || true
  echo "(payload after the handshake is ciphertext; first bytes shown below)"
  grep -a -A2 -m1 '\[P\.\]' "$HTTPS_CAP" | head -4 | cut -c1-100 || true
  echo
  if [[ "$http_hits" -gt 0 && "$https_hits" -eq 0 ]]; then
    echo "RESULT: password visible in HTTP capture, NOT visible in HTTPS capture."
  else
    echo "RESULT: unexpected (http_hits=${http_hits}, https_hits=${https_hits}); inspect manually."
  fi
} | tee "$OUT"
