# Creative Log

Running notes on everything done **beyond** the exercise requirements, and why.
This file is the raw material for the final README ("Beyond the requirements").

Format: `[Question] What was added, why it matters, where to find it`

---

## Scenario 1 - SSL/TLS

### [Q1.1] SAN (Subject Alternative Name) instead of CN only
- **What:** Added `-addext "subjectAltName=DNS:myapp.local,DNS:localhost,IP:127.0.0.1"` to the certificate command from the hint.
- **Why:** Modern clients (Chrome, curl with OpenSSL 3) match hostnames against SAN and ignore CN. The hint's CN-only certificate would fail strict hostname verification.
- **Evidence:** `scenario_1_SSL/ssl_generation.txt`, section 6.2.

### [Q1.1] Positive and negative hostname verification
- **What:** `openssl verify -verify_hostname` with a correct name (OK) and a wrong name (`error 62: hostname mismatch`).
- **Why:** Proves the SAN really works instead of just claiming it does.

### [Q1.1] Key/certificate match check and expiry check
- **What:** Compared RSA modulus hashes of key and certificate; used `-checkend` for an expiry check.
- **Why:** Mismatched key/cert is a classic production error; `-checkend` is what real monitoring uses for expiry alerts.

### [Q1.1] Observation: `CA:TRUE` on a default self-signed certificate
- **What:** Noticed `Basic Constraints: CA:TRUE` in the output and documented why a production server certificate must be `CA:FALSE`.

### [Q1.1] Private key kept out of Git
- **What:** `*.key` in `.gitignore`; key ships only in the course submission zip. Permissions set to `600`.
- **Why:** Secret hygiene; a private key in a public repo is flagged by secret scanners even if it is a lab key.

---

## Environment and workflow

- Dedicated, timestamped, instantly-flushed shell history (`HISTFILE`, `HISTTIMEFORMAT`, `PROMPT_COMMAND='history -a'`) so `commands_history.txt` can be built from real data.
- `LNAME` variable used only in the working environment; delivered scripts use `SCRIPT_DIR` and do not depend on it.
- SSH key authentication for GitHub (ed25519, configured in `~/.ssh/config`).
- Small, meaningful commits per question (Conventional Commits style).

### [Q1.2] Parameterised, defensive script
- **What:** `test_https.sh [hostname]` with default `google.com`; `set -euo pipefail`, tool checks, `SCRIPT_DIR`-relative report path, `shellcheck` clean.
- **Why:** Reusable on any host (also on our own server in Q1.3) and runnable from any directory on the instructor's machine.

### [Q1.2] Negative tests with expired and self-signed sites
- **What:** Checks `expired.badssl.com` and `self-signed.badssl.com`; expects curl exit code 60 and shows that `-k` bypasses verification (HTTP 200).
- **Why:** Proves the verification logic detects failures and shows why `-k` is dangerous.

### [Q1.2] Expiry countdown with warning threshold
- **What:** Computes days until expiry, prints OK / WARNING (<30 days) / EXPIRED.
- **Why:** Mirrors real certificate-expiry monitoring.

### [Q1.2] Certificate chain parsing bug found and fixed
- **What:** The `sed` range end pattern `^---` also matched `-----BEGIN CERTIFICATE-----`, so only the leaf certificate was shown. Changed to `^---$`. Added an "Interpretation" section to the generated report.
- **Why:** Debugging a real text-processing pitfall; the report now explains its own results.

### [Q1.3] SSLContext instead of the deprecated ssl.wrap_socket
- **What:** The hint's `ssl.wrap_socket` was removed in Python 3.12. Used `ssl.SSLContext(PROTOCOL_TLS_SERVER)` with `minimum_version = TLS 1.2`.
- **Why:** Works on every current Python and enforces a TLS floor.

### [Q1.3] Custom handler instead of SimpleHTTPRequestHandler
- **What:** `SimpleHTTPRequestHandler` would publish the working directory, including `certs/myapp.key`. A minimal handler serves only `/` and `/health`, plus an HSTS header.
- **Why:** Secure-by-default design; avoids leaking the private key.

### [Q1.3] Real certificate verification instead of `curl -k`
- **What:** Tests use `--cacert`, `--resolve` (hostname spoofing without editing /etc/hosts), a wrong-hostname negative test, and a TLS 1.1 rejection test.
- **Why:** `-k` disables authentication; the tests prove that verification, SAN and the TLS floor actually work.

### [Q1.3] HEAD support bug found by testing
- **What:** `curl -I` returned `501 Unsupported method ('HEAD')` because the handler only had `do_GET`. Added `do_HEAD` sharing one `_respond()` (same headers, no body).
- **Why:** The response-header check (HSTS) was impossible before; found only because the test output was read, not just run.

### [Q1.3] Proving the TLS floor
- **What:** `openssl s_client -tls1_1 -cipher 'DEFAULT:@SECLEVEL=0'` shows the server's `alert protocol version`; a TLS 1.2 control connection succeeds.
- **Why:** `curl --tls-max 1.1` failing could be caused by the client's own security level and would not prove server behaviour.

### [Q1.2] Readable certificate chain output
- **What:** Fixed the `sed` range end (`^---$`) so the whole chain (leaf, intermediate, cross-signed root) is shown, then filtered the output to `s:`/`i:`/`a:`/`v:` lines to drop the base64 PEM blocks. Added an explanation of Google's three-level chain.
- **Why:** The first fix exposed the full chain but flooded the report with PEM text; a report has to be readable, not just correct.

### [Q1.3] Known cosmetic limitation documented
- **What:** The command echo in test 9 of `https_server_test.txt` lost its quotes; a note in the file gives the real command.
- **Why:** Honest documentation beats silently shipping a misleading line.

### [Q1.4] Best practices tied to lab evidence
- **What:** Ten practices instead of the required five; each one points to the file/test in this repo that demonstrates it. Added a Mermaid TLS 1.3 handshake diagram and a "What HTTPS does not do" section.
- **Why:** Shows applied understanding instead of a generic article, and honest limits of the technology.

### [Q1.4] Reproducibility without the private key
- **What:** `extras/generate_certs.sh` recreates key + certificate after a fresh clone. Refuses to overwrite an existing key without `--force`; `umask 077` so the key is never world-readable, even briefly.
- **Why:** The key is intentionally not in Git; anyone (e.g. a reviewer) can still reproduce the whole scenario.

### [Q1.4] Live proof: HTTP leaks, HTTPS does not
- **What:** `extras/sniff_http_vs_https.sh` sends the same fake login to an HTTP and an HTTPS server on loopback, captures with `tcpdump` and counts occurrences of the password in each capture. Result in `extras/http_vs_https_capture.txt`.
- **Why:** Turns the theory in section 4 of `ssl_best_practices.md` into measured evidence. The same technique will be reused to show FTP's plain-text password in Scenario 2.

### [Extras] Lesson: background processes and timeouts
- **What:** A `| tee ... &` change broke `$!` handling and the script hung; reverted it, silenced SC2024 with a documented `shellcheck disable`, and added `curl --max-time 5` and `timeout` when testing.
- **Why:** Scripts that start background processes must never wait forever; every network call needs a timeout, and every change must be re-run, not only linted.

## Scenario 5 - SSH

### [Q5.1] RSA vs ed25519 measured, three key formats, proof of key auth
- **What:** Generated both key types, compared sizes, converted the public key to OpenSSH/RFC4716/PEM, and proved passwordless login with `PasswordAuthentication=no` plus `ssh -v` evidence.
- **Why:** Shows why ed25519 is preferred and proves the login used the key, not a password.
- **Note:** the exercise says `~/ssh/config`; the correct path is `~/.ssh/config`. The sample config uses generic values so no personal data is published.

---
## Tagging convention (added later)
Each entry below may carry `Instructor-facing: yes/no`. "yes" = worth mentioning to the instructor
(it affects correctness, understanding or documentation quality of a graded item).
Already instructor-facing: Q1.1 SAN + hostname tests, Q1.2 negative tests, Q1.3 SSLContext/HEAD/TLS-floor proof,
Q1.4 evidence-linked best practices, Q5.1 key comparison and `~/.ssh/config` path correction.

### [Q5.2] Two-host proof of tunnel direction
- **What:** `extras/ssh_tunnel_lab/` builds two Docker containers (client, server) with throwaway keys and demonstrates `-L`, `-R`, `-D` including negative checks (the port is NOT listening on the other host) and a chained tunnel.
- **Why:** On one machine `-L` and `-R` are indistinguishable; two hosts prove the direction. Self-cleaning (trap), `ExitOnForwardFailure`, no ports published on the VM.
- **Also learned:** a transient `apt` "Hash Sum mismatch" during the image build was a network/mirror problem; `apt` refused the corrupt index (a security feature) and a retry fixed it.
- **Instructor-facing:** yes

### [Q5.3] Live proof of the hardened sshd settings
- **What:** `extras/sshd_hardening_test.sh` runs sshd with the hardened settings in a disposable container: key login works; password login, root and unknown users are refused; a forwarded connection is refused (`refused local port forward` in the log). The VM's own sshd is never modified; the real config was only validated with `sshd -t`.
- **Why:** A config that merely parses is not proof it works. Also found: a first version of the forwarding test passed without proving anything (forwarding is only refused when the tunnel is used), so the test was rewritten.
- **Instructor-facing:** yes

### [Q5.3] Log-monitoring demo on a sample log
- **What:** `ssh_security_guide.txt` shows per-IP and per-username failure counting on a synthetic log using reserved documentation IPs (RFC 5737), plus `sshd -T` output for the effective configuration.
- **Why:** Demonstrates the technique without publishing real logs, IPs or usernames.
- **Instructor-facing:** yes

## Scenario 3 - HTTP

### [Q3.1] Both options delivered, isolated and tested
- **What:** Python server serving only `site/` (path traversal blocked, `/crash` for a deliberate 500) and an Nginx virtual host (default_server 444, custom 404/50x pages, security headers, hidden files denied) tested in a read-only-mounted Docker container instead of installing Nginx.
- **Why:** Avoids the "serve the current directory" pitfall seen in Q1.3, produces a real 500 for Q3.2 (public APIs never return one), and shows how Host-header virtual hosts are chosen.
- **Also learned:** a leftover background server from an earlier test kept port 8080 busy and the new one exited; the guide output must come from a fresh server, so stale processes are checked before every regeneration.
- **Instructor-facing:** yes

## Scenario 4 - DNS

### [Q4.1] Diagnosing a filtered DNS path and working around it
- **What:** AAAA queries returned `NOERROR` with zero answers on every resolver, even `8.8.8.8` (reply had the `aa` flag and no EDNS). Diagnosed with `dig` header output, then fetched real AAAA records over DNS-over-HTTPS and documented the anomaly in `dns_records_explained.md`.
- **Why:** Shows troubleshooting instead of pasting empty output; honest about what was proven versus suspected.
- **Mistake caught:** a guard in my own command did not stop the shell and a wrong claim ("fetched via 8.8.8.8") reached the repo; it was found by re-reading the output and fixed in a follow-up commit.
- **Instructor-facing:** yes

### [Extras] Earlier DNS lab kept
- **What:** a working Bind zone for `devops.test` with an automated test script was moved to `extras/dns_lab_devops_test/` because the exercise requires `example.local`.

### [Q4.2/Q4.3] Evidence-based statements
- **What:** Verified the short-TTL anomaly by querying the upstream resolver directly (TTL 5 even without the local cache, while the same name had TTL 300 over DoH). Noticed that a "first" query can already be cached (1 ms) and softened the script comment. CDN document uses real headers from three sites, including a Cloudflare-fronted URL that answered 403 to HEAD, reported as is.
- **Why:** Claims in the documents match what was measured, and uncertainty is labelled as interpretation.
- **Instructor-facing:** yes

### [Q4.4] Theory question verified on a real BIND server
- **What:** Added the records the exercise requires but the hint omits (`ftp`, and an A record for `ns1`), validated with `named-checkzone`/`named-checkconf -z`, ran the zone in a disposable BIND container on loopback and queried it with dig, including an NXDOMAIN with the `aa` flag. Documented the `.local`/mDNS pitfall.
- **Why:** The hint zone would fail `named-checkzone`-style review; running it proves the answer instead of claiming it. A stale config mounted by mistake produced `REFUSED`, which is documented as a troubleshooting lesson.
- **Instructor-facing:** yes

## Scenario 2 - FTP
- [Q2.1] Two modes (authenticated and anonymous download-only), start/stop actions, localhost only.
- [Q2.2] Script keeps the password off the command line and verifies the round trip with cmp.
- [Extras] FTP password visible in a tcpdump capture (ftp_plaintext_capture.txt).

## Scenario 6 - Monitoring
- [Q6.2] Events from several log files are sorted by timestamp before taking the latest 10.

## Scenario 7 - Troubleshooting
- [Q7.2] The script reports bottlenecks from measured values, not only general advice.
- [Q7.3] Two timeout types simulated: SSH banner exchange and TCP connect (firewall DROP).

## Final review fixes (what and why)
- [Q2.1] setup_ftp.sh skips apt when vsftpd is already installed. Why: a busy apt lock stopped the setup and left the service down.
- [Q3.2] Response headers added to the report. Why: the exercise requires them.
- [Q5.3] sshd test no longer exits 143. Why: pkill -f also matched the shell that ran it.
- [Q6.1-6.2] Output paths are relative to the script. Why: scripts must work from any directory.
- [Q6.2] IPs in address=... fields (DHCP leases) are counted. Why: only 127.0.0.1 was reported before.
- [Q7.3] TCP timeout is produced with a temporary iptables DROP rule. Why: on this VM a reserved test address (192.0.2.1) accepted the connection, so it did not prove a TCP timeout.
