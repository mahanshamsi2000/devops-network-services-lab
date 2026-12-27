#!/usr/bin/env bash
#==============================================================================
# sshd_hardening_test.sh - Prove the hardened sshd settings in a disposable container.
#
# Starts sshd inside a container using the hardened settings (adapted: user "lab",
# port 2222), then tests: key login OK, password login refused, root refused,
# unknown user refused, and shows the failed attempts in the sshd log.
# The VM's own sshd is never touched.
#
# Usage:  extras/sshd_hardening_test.sh       Needs: bash, docker, image sshlab-image
# Output: extras/sshd_hardening_test_output.txt
#==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HARDENED="${SCRIPT_DIR}/../scenario_5_SSH/sshd_config_hardened"
OUT="${SCRIPT_DIR}/sshd_hardening_test_output.txt"
CTR=sshhard-test; IMG=sshlab-image
WORK="$(mktemp -d)"

command -v docker > /dev/null 2>&1 || { echo "ERROR: docker is required." >&2; exit 1; }
DOCKER=(docker)
"${DOCKER[@]}" info > /dev/null 2>&1 || DOCKER=(sudo docker)
"${DOCKER[@]}" image inspect "$IMG" > /dev/null 2>&1 || { echo "ERROR: build image first: docker build -t $IMG extras/ssh_tunnel_lab/" >&2; exit 1; }

cleanup() { "${DOCKER[@]}" rm -f "$CTR" > /dev/null 2>&1 || true; rm -rf "$WORK"; }
trap cleanup EXIT
cleanup_first() { "${DOCKER[@]}" rm -f "$CTR" > /dev/null 2>&1 || true; }
cleanup_first

# Adapt the hardened sample to the container: user lab, drop host-specific lines.
sed -e 's/^AllowUsers .*/AllowUsers lab/' \
    -e 's/^AllowTcpForwarding no.*/AllowTcpForwarding no/' \
    -e '/^Banner /d' -e '/^Protocol /d' -e '/^UsePAM /d' -e '/^AddressFamily /d' \
    "$HARDENED" > "${WORK}/sshd_config_test"

ssh-keygen -q -t ed25519 -N "" -f "${WORK}/id" -C "throwaway-hardening"

"${DOCKER[@]}" run -d --name "$CTR" "$IMG" sleep infinity > /dev/null
"${DOCKER[@]}" cp "${WORK}/sshd_config_test" "$CTR":/etc/ssh/sshd_config_test
"${DOCKER[@]}" cp "${WORK}/id.pub" "$CTR":/home/lab/.ssh/authorized_keys
"${DOCKER[@]}" cp "${WORK}/id" "$CTR":/home/lab/.ssh/id
# shellcheck disable=SC2016  # expanded inside the container on purpose
"${DOCKER[@]}" exec -u root "$CTR" bash -c '
  chown lab:lab /home/lab/.ssh/authorized_keys /home/lab/.ssh/id
  chmod 600 /home/lab/.ssh/authorized_keys /home/lab/.ssh/id
  usermod -p "$(openssl passwd -6 TestPass123 2>/dev/null || echo x)" lab 2>/dev/null || true
  /usr/sbin/sshd -t -f /etc/ssh/sshd_config_test
  /usr/sbin/sshd -f /etc/ssh/sshd_config_test -E /var/log/sshd_test.log'

SO="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -p 2222"
t() { echo; echo "\$ $1"; "${DOCKER[@]}" exec -u lab "$CTR" bash -c "$2" 2>&1 || echo "[exit code: $?]"; }

{
echo "Hardened sshd live test   ($(date '+%F %T'))   (container, port 2222, settings from sshd_config_hardened)"
t "1. key login as lab (expected: success)" \
  "ssh $SO -i ~/.ssh/id -o IdentitiesOnly=yes -o BatchMode=yes lab@127.0.0.1 'echo KEY LOGIN OK as \$(whoami)'"
t "2. password-only login (expected: Permission denied)" \
  "ssh $SO -o PubkeyAuthentication=no -o PreferredAuthentications=password -o BatchMode=yes lab@127.0.0.1 true"
t "3. root login with the same key (expected: Permission denied)" \
  "ssh $SO -i ~/.ssh/id -o IdentitiesOnly=yes -o BatchMode=yes root@127.0.0.1 true"
t "4. unknown user (expected: Permission denied)" \
  "ssh $SO -i ~/.ssh/id -o IdentitiesOnly=yes -o BatchMode=yes hacker@127.0.0.1 true"
t "5. port forwarding disabled (open a -L tunnel, then use it; expected: channel refused)" \
  "ssh $SO -i ~/.ssh/id -o IdentitiesOnly=yes -o BatchMode=yes -f -N -L 18080:127.0.0.1:2222 lab@127.0.0.1; sleep 1; ssh-keyscan -T 3 -p 18080 127.0.0.1 2>&1 | head -2; echo '(no SSH banner above = forwarded connection was refused)'; pkill -f 'ssh .*-L 18080' || true"

echo; echo "### sshd log (failed attempts, as seen by monitoring)"
"${DOCKER[@]}" exec -u root "$CTR" bash -c "grep -E 'Accepted|Failed|Invalid user|not allowed|refused|administratively|Connection closed' /var/log/sshd_test.log | cut -c1-150 | tail -15"
echo; echo "### counting failed attempts per user (technique for Q5.3 monitoring)"
"${DOCKER[@]}" exec -u root "$CTR" bash -c "grep -E 'Invalid user|not allowed because' /var/log/sshd_test.log | sed -E 's/^(Invalid user|User) ([^ ]+) .*/\\2/' | sort | uniq -c | sort -rn"
} 2>&1 | tee "$OUT"
