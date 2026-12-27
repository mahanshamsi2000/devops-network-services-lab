# SSL/TLS Best Practices

Scenario 1 / Q1.4. Written alongside the hands-on work in Q1.1 to Q1.3; the
"Lab evidence" notes point to files in this folder that demonstrate each point.

---

## 1. SSL vs TLS

**TLS (Transport Layer Security) is the successor of SSL (Secure Sockets
Layer).** SSL was designed by Netscape in the mid-1990s. After SSL 3.0 the
protocol was standardized by the IETF and renamed TLS. The name "SSL
certificate" survives in everyday speech, but any modern "SSL" connection is
really TLS.

| Protocol | Year | Status |
|---|---|---|
| SSL 2.0 | 1995 | Broken, prohibited (RFC 6176) |
| SSL 3.0 | 1996 | Broken by the POODLE attack (2014), prohibited (RFC 7568) |
| TLS 1.0 | 1999 | Deprecated (RFC 8996, 2021) |
| TLS 1.1 | 2006 | Deprecated (RFC 8996, 2021) |
| TLS 1.2 | 2008 | Secure when configured well; still widely used |
| TLS 1.3 | 2018 | Current standard (RFC 8446); preferred |

What TLS 1.3 improves over 1.2:

- **Faster handshake:** one round trip instead of two.
- **Removed legacy cryptography:** no RSA key exchange, no CBC-mode ciphers, no
  RC4, no 3DES, no compression.
- **Forward secrecy is mandatory:** every session uses ephemeral keys, so a
  stolen server key cannot decrypt previously recorded traffic.
- **More of the handshake is encrypted**, including the server certificate.

Lab evidence: our server negotiated `TLSv1.3 / TLS_AES_256_GCM_SHA384`
(`https_server_test.txt`, tests 1 and 7).

---

## 2. Self-signed vs CA-signed certificates

A certificate binds a public key to an identity. What differs is **who vouches
for that binding**.

| | Self-signed | CA-signed |
|---|---|---|
| Signed by | Its own private key (Issuer == Subject) | A Certificate Authority |
| Trusted by browsers/OS | No, a warning is shown | Yes, if the CA is in the trust store |
| Cost | Free | Free (Let's Encrypt) or paid (commercial CAs) |
| Identity validation | None | Domain control at least (DV); organization for OV/EV |
| Revocation | Not practical | CRL / OCSP |
| Typical use | Local development, labs, tests | Public websites and APIs |
| Setup effort | One openssl command | Request, validate, install, renew |

A third option sits between them: a **private (internal) CA**, for example
`mkcert`, `step-ca` or an enterprise PKI. Internal clients are configured to
trust that one CA, and every internal service gets a properly chained
certificate. This is the right answer for internal services that cannot use a
public CA.

A **chain of trust** is: leaf certificate, signed by an intermediate CA, signed
by a root CA that is already in the client's trust store. A self-signed
certificate has no chain; it is its own root, so the client has no reason to
trust it unless told to (`curl --cacert`).

Lab evidence:
- `ssl_generation.txt`: Subject == Issuer, `openssl verify` against itself.
- `https_server_test.txt`, test 4: without `--cacert`, curl rejects our
  certificate (exit 60).
- `https_test_report.txt`, section 2: Google's real three-level chain.

---

## 3. Ten SSL/TLS best practices

**1. Allow only TLS 1.2 and TLS 1.3; prefer 1.3.**
SSL 2.0/3.0 and TLS 1.0/1.1 have known weaknesses and are formally deprecated.
Lab evidence: `https_server.py` sets `minimum_version = TLSv1_2`; test 6 shows
the server answering `alert protocol version` to a TLS 1.1 client.

**2. Use strong, forward-secret cipher suites.**
Prefer AEAD suites (AES-GCM, ChaCha20-Poly1305) with ephemeral key exchange
(ECDHE). Disable RC4, 3DES, export-grade and NULL ciphers.
Lab evidence: negotiated cipher `TLS_AES_256_GCM_SHA384`.

**3. Always verify certificates; never use `curl -k` in scripts.**
Disabling verification keeps the encryption but removes authentication, which
makes man-in-the-middle attacks trivial.
Lab evidence: `test_https.sh` negative tests (`expired.badssl.com` and
`self-signed.badssl.com` return 200 only with `-k`); `https_server_test.txt`
tests 4 and 5.

**4. Put every hostname in the SAN and make names match.**
Modern clients ignore CN and check Subject Alternative Name only.
Lab evidence: `openssl verify -verify_hostname` accepts `myapp.local` and
rejects `evil.example.com` (`ssl_generation.txt`, section 6.2).

**5. Protect private keys.**
Restrictive permissions (`chmod 600`), a dedicated service account, never in
version control, and in production a secrets manager, KMS or HSM. Generate
a new key when compromise is suspected.
Lab evidence: `myapp.key` is mode 600 and excluded by `.gitignore`.

**6. Automate renewal and monitor expiry.**
Expired certificates are one of the most common causes of outages. Use ACME
automation (certbot, acme.sh, cert-manager) and alert before expiry.
Lab evidence: `openssl x509 -checkend` and the days-left warning in
`test_https.sh`.

**7. Enable HSTS (HTTP Strict Transport Security).**
`Strict-Transport-Security: max-age=31536000` tells browsers to use HTTPS only
for this host, which defeats downgrade and SSL-stripping attacks. Add
`includeSubDomains` only when all subdomains support HTTPS.
Lab evidence: header present in `https_server_test.txt`, test 8.

**8. Redirect all HTTP to HTTPS.**
Keep port 80 open only to answer with a 301 redirect to the HTTPS URL, and
avoid mixed content (HTTP resources on an HTTPS page).

**9. Use adequate key sizes and modern signature algorithms.**
RSA 2048 bits or more, or ECDSA P-256; SHA-256 or stronger. MD5 and SHA-1
signatures must not be used.
Lab evidence: `sha256WithRSAEncryption`, 2048-bit key.

**10. Serve the complete chain and consider OCSP stapling.**
The server must send the leaf plus intermediate certificates, otherwise some
clients fail to build the chain. OCSP stapling lets the server deliver fresh
revocation status without each client contacting the CA. CAA DNS records
additionally restrict which CAs may issue certificates for your domain.
Lab evidence: `test_https.sh` prints Google's full chain and
`Verify return code: 0 (ok)`.

---

## 4. Why HTTP is unsafe, and what HTTPS guarantees

HTTP sends everything as plain text. Anyone on the path (shared Wi-Fi, a
compromised router, an ISP) can do three things:

1. **Eavesdrop:** read passwords, cookies and page content.
2. **Tamper:** modify responses, for example inject ads or malware.
3. **Impersonate:** pose as the server, because nothing proves identity.

HTTPS is HTTP inside a TLS tunnel. TLS answers each threat:

| Threat | TLS property | Mechanism |
|---|---|---|
| Eavesdropping | **Confidentiality** | Symmetric encryption (e.g. AES-GCM) with keys agreed in the handshake |
| Tampering | **Integrity** | Authenticated encryption; any modified byte makes decryption fail |
| Impersonation | **Authentication** | The server proves it owns the private key of a certificate signed by a trusted CA |

Simplified TLS 1.3 handshake:

```mermaid
sequenceDiagram
    participant C as Client
    participant S as Server
    C->>S: ClientHello (TLS versions, cipher suites, key share, SNI)
    S->>C: ServerHello (chosen cipher suite, key share)
    Note over C,S: Both sides derive the session keys. Everything below is encrypted.
    S->>C: Certificate, CertificateVerify, Finished
    Note over C: Client validates chain, hostname and expiry
    C->>S: Finished
    C->>S: HTTP request (encrypted)
    S->>C: HTTP response (encrypted)
```

Key idea: asymmetric cryptography (certificate, key exchange) is used only to
**authenticate the server and agree on a shared secret**. The bulk traffic is
then protected with fast symmetric encryption.

### What HTTPS does not do

- It does not hide **which host** you connect to: the destination IP address
  and, normally, the SNI hostname are visible (Encrypted Client Hello is
  closing this gap).
- It does not prove a site is **trustworthy**: a phishing site can have a valid
  certificate. DV certificates prove domain control only.
- It does not protect against a **compromised server or client**; the data is
  decrypted at both endpoints.
- It is only as strong as its **configuration** (practices 1 to 10 above).
