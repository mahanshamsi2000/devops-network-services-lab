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
