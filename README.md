# DevOps Network Services Lab (network_02)

Seven scenarios: TLS, FTP, HTTP, DNS/CDN, SSH, monitoring and troubleshooting.
Tested on an Ubuntu 22.04 virtual machine, with Docker for isolated experiments.

## Structure

| Folder | Content |
|---|---|
| `scenario_1_SSL` | Self-signed certificate, HTTPS test script, Python HTTPS server, best practices |
| `scenario_2_FTP` | vsftpd setup (authenticated and anonymous), FTP client script, FTP/SFTP/SCP comparison |
| `scenario_3_HTTP` | Python server, Nginx virtual host, HTTP methods test, header analysis |
| `scenario_4_DNS` | Record types, DNS analyzer, CDN, BIND zone for `example.local` |
| `scenario_5_SSH` | Keys, client config, tunnels, hardened `sshd_config` |
| `scenario_6_Monitoring` | Network monitor, log analysis, dashboard (with screenshots) |
| `scenario_7_Troubleshooting` | Website, slow network and SSH timeout cases |
| `extras` | Work beyond the requirements (see below) |

`commands_history.txt` is a curated list of commands; `commands_history_full.txt` is the full, sanitized shell history.

## Quick start (from the project root)

```bash
python3 scenario_1_SSL/https_server.py                # https://localhost:8443
python3 scenario_3_HTTP/http_server.py                # http://127.0.0.1:8080
bash scenario_3_HTTP/test_http_methods.sh             # needs the HTTP server running
sudo bash scenario_2_FTP/setup_ftp.sh install         # or install-anonymous; changes /etc/vsftpd.conf
bash scenario_6_Monitoring/network_monitor.sh         # needs iftop and sudo
bash scenario_7_Troubleshooting/diagnose_slow_network.sh
```

The private key `myapp.key` is a lab key. It is excluded from Git; recreate it with `extras/generate_certs.sh`.

## Beyond the requirements, and why

| What | Why | Where |
|---|---|---|
| Certificate with SAN, positive and negative hostname checks | Modern clients match names against SAN, not CN | `scenario_1_SSL/ssl_generation.txt` |
| `SSLContext`, TLS 1.2 minimum, handler that serves no files | `ssl.wrap_socket` was removed in Python 3.12; the key must not be downloadable | `https_server.py` |
| Password seen in HTTP but not in HTTPS capture | Measured proof instead of theory | `extras/sniff_http_vs_https.sh` |
| FTP password visible in a packet capture | Shows why SFTP/SCP should be used | `extras/ftp_plaintext_capture.txt` |
| Both Python and Nginx options, custom error pages | Compare a simple server with a virtual host | `scenario_3_HTTP` |
| BIND zone loaded and queried in a container | A configuration is proven by running it | `bind_explanation.txt` |
| Two-container tunnel lab | On one machine `-L` and `-R` look the same | `extras/ssh_tunnel_lab` |
| Live test of the hardened SSH settings | Valid syntax does not prove behaviour | `extras/sshd_hardening_test.sh` |
| Log events sorted by time across files | "Latest 10" must really be the newest | `analyze_logs.sh` |
| Bottlenecks identified from measured values | A diagnosis, not only general advice | `diagnose_slow_network.sh` |
| Two SSH timeout types (banner and TCP connect) | They have different causes | `timeout_test.sh` |
| Earlier BIND lab for `devops.test` with tests | Extra practice, separate from the Q4.4 answer | `extras/dns_lab_devops_test` |

Full notes: `extras/CREATIVE_LOG.md`.

## Observations and limitations

- On this network, DNS over port 53 returned no AAAA answers and very short TTLs; AAAA data was taken over DNS-over-HTTPS and this is documented.
- Stack Overflow answered `curl` with a 403 Cloudflare challenge, so its final headers belong to that page.
- FTP listens on localhost only and is not encrypted.
- Outputs are snapshots; host name, user name and private IPs were anonymized in most files.

## Assistance

I used an AI assistant to review the work and fix problems. I ran the commands on my VM and checked the results.
