#!/usr/bin/env bash
set -Eeuo pipefail

PORT=22222
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="${SCRIPT_DIR}/timeout_test.log"

for cmd in python3 ssh timeout ss; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: $cmd is required."
        exit 1
    }
done

if ss -lnt | grep -q ":${PORT} "; then
    echo "ERROR: Port $PORT is already in use."
    exit 1
fi

echo "Starting temporary TCP server on 127.0.0.1:$PORT ..."

python3 -c '
import socket, time
s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", 22222))
s.listen(1)
conn, addr = s.accept()
time.sleep(10)
conn.close()
s.close()
' &

SERVER_PID=$!

cleanup() {
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
}
trap cleanup EXIT

sleep 1

echo "Testing SSH handshake timeout..."
set +e
timeout 5 ssh \
    -vv \
    -o ConnectTimeout=10 \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -p "$PORT" \
    testuser@127.0.0.1 \
    > "$LOG_FILE" 2>&1

RESULT=$?
set -e

echo
echo "===== TEST RESULT ====="
echo "SSH exit code: $RESULT"

if [[ "$RESULT" -eq 124 ]]; then
    echo "PASS: SSH operation was stopped by the 5-second timeout."
else
    echo "The SSH client exited before the outer timeout."
    exit 1
fi

echo "Detailed output: $LOG_FILE"
echo
tail -n 8 "$LOG_FILE"

echo
echo "===== TEST 2: firewall drops packets (TCP connect timeout) ====="
# Temporary DROP rule on loopback only; removed right after the test (or on exit).
RULE=(INPUT -i lo -p tcp --dport 22223 -j DROP)
sudo iptables -I "${RULE[@]}"
trap 'sudo iptables -D "${RULE[@]}" 2>/dev/null || true; cleanup' EXIT
OUT=$(ssh -o BatchMode=yes -o ConnectTimeout=5 -p 22223 testuser@127.0.0.1 true 2>&1) && RC=0 || RC=$?
sudo iptables -D "${RULE[@]}"
trap cleanup EXIT
echo "$OUT"
echo "SSH exit code: $RC"
if grep -q "port 22223: Connection timed out" <<< "$OUT"; then
    echo "PASS: dropped packets cause a TCP connect timeout."
else
    echo "FAIL: unexpected result (see message above)."
    exit 1
fi
