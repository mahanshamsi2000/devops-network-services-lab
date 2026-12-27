#!/usr/bin/env bash
#==============================================================================
# run_lab.sh - Prove the direction of ssh -L, -R and -D with two real hosts.
#
# Two containers on a private Docker network: "server" (internal web service on
# its own loopback) and "client" (dev app on its own loopback). All keys are
# throwaway and deleted afterwards. Nothing is published on the VM's ports.
#
# Usage:  extras/ssh_tunnel_lab/run_lab.sh      Needs: bash, docker
# Output: extras/ssh_tunnel_lab/lab_output.txt
#==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${SCRIPT_DIR}/lab_output.txt"
NET=sshlab-net; IMG=sshlab-image; SRV=sshlab-server; CLI=sshlab-client
WORK="$(mktemp -d)"

command -v docker > /dev/null 2>&1 || { echo "ERROR: docker is required." >&2; exit 1; }
DOCKER=(docker)
"${DOCKER[@]}" info > /dev/null 2>&1 || DOCKER=(sudo docker)

cleanup() {
  "${DOCKER[@]}" rm -f "$SRV" "$CLI" > /dev/null 2>&1 || true
  "${DOCKER[@]}" network rm "$NET" > /dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT
cleanup_first() { "${DOCKER[@]}" rm -f "$SRV" "$CLI" > /dev/null 2>&1 || true; "${DOCKER[@]}" network rm "$NET" > /dev/null 2>&1 || true; }
cleanup_first

# run a command as user "lab" in a container
as_lab() { local c="$1"; shift; "${DOCKER[@]}" exec -u lab "$c" bash -c "$*"; }
show()   { echo; echo "\$ [$1] $2"; as_lab "$1" "$2" 2>&1 || echo "[exit code: $?]"; }

SSH_OPTS="-i ~/.ssh/id -o IdentitiesOnly=yes -o BatchMode=yes -o ExitOnForwardFailure=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"

"${DOCKER[@]}" build -q -t "$IMG" "$SCRIPT_DIR" > /dev/null
ssh-keygen -q -t ed25519 -N "" -f "${WORK}/id" -C "throwaway-lab"
"${DOCKER[@]}" network create "$NET" > /dev/null

"${DOCKER[@]}" run -d --name "$SRV" --network "$NET" --network-alias server "$IMG" /usr/sbin/sshd -D -e > /dev/null
"${DOCKER[@]}" run -d --name "$CLI" --network "$NET" "$IMG" sleep infinity > /dev/null

"${DOCKER[@]}" cp "${WORK}/id.pub" "$SRV":/home/lab/.ssh/authorized_keys
"${DOCKER[@]}" exec -u root "$SRV" bash -c 'chown lab:lab /home/lab/.ssh/authorized_keys && chmod 600 /home/lab/.ssh/authorized_keys'
"${DOCKER[@]}" cp "${WORK}/id" "$CLI":/home/lab/.ssh/id
"${DOCKER[@]}" exec -u root "$CLI" bash -c 'chown lab:lab /home/lab/.ssh/id && chmod 600 /home/lab/.ssh/id'

"${DOCKER[@]}" exec -d -u lab "$SRV" python3 -m http.server 9000 --bind 127.0.0.1 --directory /srv/server_site
"${DOCKER[@]}" exec -d -u lab "$CLI" python3 -m http.server 3000 --bind 127.0.0.1 --directory /srv/client_site

for _ in $(seq 1 15); do
  as_lab "$CLI" "ssh ${SSH_OPTS} lab@server true" 2> /dev/null && break
  sleep 1
done
as_lab "$CLI" "ssh ${SSH_OPTS} lab@server true" || { echo "ERROR: ssh from client to server failed" >&2; exit 1; }

{
echo "SSH tunnel direction lab   ($(date '+%F %T'))"
echo "Hosts: client (dev app on its 127.0.0.1:3000 = CLIENT-SIDE), server (internal page on its 127.0.0.1:9000 = SERVER-SIDE)"

echo; echo "### 0. Baseline: the client cannot reach the server's loopback service"
show "$CLI" "curl -s --max-time 3 http://127.0.0.1:9000/ || echo 'no service on client port 9000'"

echo; echo "### 1. LOCAL forward (-L): listening port opens on the CLIENT, target is resolved on the SERVER"
show "$CLI" "ssh -f -N -L 18080:127.0.0.1:9000 ${SSH_OPTS} lab@server"
show "$CLI" "curl -s --max-time 3 http://127.0.0.1:18080/"
show "$CLI" "ss -ltn | grep 18080 | head -1"
show "$SRV" "ss -ltn | grep 18080 || echo 'port 18080 is NOT listening on the server'"

echo; echo "### 2. REMOTE forward (-R): listening port opens on the SERVER, target is resolved on the CLIENT"
show "$CLI" "ssh -f -N -R 19000:127.0.0.1:3000 ${SSH_OPTS} lab@server"
show "$SRV" "curl -s --max-time 3 http://127.0.0.1:19000/"
show "$SRV" "ss -ltn | grep 19000 | head -1"
show "$CLI" "ss -ltn | grep 19000 || echo 'port 19000 is NOT listening on the client'"

echo; echo "### 3. DYNAMIC forward (-D): SOCKS proxy on the CLIENT, destinations resolved by the SERVER"
show "$CLI" "ssh -f -N -D 11080 ${SSH_OPTS} lab@server"
show "$CLI" "curl -s --max-time 3 --socks5-hostname 127.0.0.1:11080 http://127.0.0.1:9000/"
show "$CLI" "curl -s --max-time 3 --socks5-hostname 127.0.0.1:11080 http://127.0.0.1:19000/"

cat << 'TXT'

=== Interpretation ===
* Test 0: "127.0.0.1" on the client is the client itself; the server's internal page is not visible.
* -L (test 1): the client got SERVER-SIDE through port 18080 on the client. The server
  has no such listener: the port opens where you type the command, the target is
  looked up at the far end.
* -R (test 2): the server got CLIENT-SIDE through port 19000 on the server. The client has no
  such listener: the direction is reversed, the server reaches into the client.
* -D (test 3): one SOCKS port on the client reaches different destinations. "127.0.0.1:9000"
  was resolved on the server (SERVER-SIDE), and 127.0.0.1:19000 on the server is the -R tunnel
  back to the client (CLIENT-SIDE): tunnels can be chained.
* StrictHostKeyChecking=no is acceptable here only because both hosts are disposable
  containers with throwaway keys. Never use it for real servers (man-in-the-middle risk).
TXT
} 2>&1 | tee "$OUT"
