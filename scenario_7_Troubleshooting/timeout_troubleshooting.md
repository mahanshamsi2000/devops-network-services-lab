# SSH Connection Timeout Troubleshooting

## Scenario
An administrator cannot connect to a remote server because the SSH connection times out.

## Possible Causes

1. Server is down:
   - Diagnostic: ping -c 4 SERVER_IP
   - Solution: Verify that the server is powered on and reachable.

2. Incorrect IP address or hostname:
   - Diagnostic: getent hosts SERVER_NAME
   - Solution: Correct the IP address or DNS record.

3. Wrong SSH port:
   - Diagnostic: nc -zv -w 5 SERVER_IP 22
   - Solution: Verify the SSH port and use ssh -p PORT.

4. Firewall blocking SSH:
   - Diagnostic: sudo ufw status verbose
   - Solution: Allow TCP traffic on the correct SSH port from trusted addresses.

5. Routing problem:
   - Diagnostic: ip route get SERVER_IP
   - Solution: Correct the gateway or routing table.

6. SSH service stopped:
   - Diagnostic: sudo systemctl status ssh
   - Solution: sudo systemctl restart ssh

7. DNS failure:
   - Diagnostic: dig SERVER_NAME
   - Solution: Correct DNS records or resolver settings.

## Diagnostic Sequence

1. Verify hostname and IP.
2. Check routing.
3. Test basic reachability.
4. Test TCP port 22 with netcat.
5. Check SSH service on the server.
6. Review firewall rules.
7. Investigate DNS.

## Understanding Results

- Connection timed out: Packets may be dropped or filtered.
- Connection refused: Host responded but the port is not accepting connections.
- No route to host: Routing or network reachability problem.
- Name or service not known: DNS resolution failed.

## Local Timeout Simulation

The companion timeout_test.sh script starts a temporary local TCP server that accepts a connection but does not send an SSH banner. The SSH client waits until the timeout terminates the test.

## Security Notes

- Prefer key-based authentication.
- Restrict SSH access to trusted sources.
- Keep SSH updated.
- Do not disable firewall protection to troubleshoot.
- Never include passwords or private keys in reports.
