# DNS Record Types Explained

Scenario 4 / Q4.1. Every record type below is explained, given a real-world use
case, and shown with **live `dig` output** captured from the lab VM (the values
in the answers change over time, TTLs count down, and large sites rotate IPs).

How to read a `dig` answer line:

```
name            TTL   class  type  data
google.com.     300   IN     A     142.250.x.x
```

`TTL` is how many seconds a resolver may cache the answer.

---

## 1. A (IPv4 address)
Maps a name to an IPv4 address. **Use case:** pointing `www.example.com` to the
web server so browsers can connect.

```
$ dig google.com A +noall +answer
    google.com.		5	IN	A	142.251.127.138
    google.com.		5	IN	A	142.251.127.101
    google.com.		5	IN	A	142.251.127.100
    google.com.		5	IN	A	142.251.127.102
    google.com.		5	IN	A	142.251.127.139
    google.com.		5	IN	A	142.251.127.113
```

## 2. AAAA (IPv6 address)
Same as A, but for IPv6 (128-bit). **Use case:** reachability for IPv6-only
clients (mobile networks); sites usually publish A and AAAA together.

```
$ dig google.com AAAA +noall +answer     (data fetched via DNS-over-HTTPS, see note)
    google.com.	300	IN	AAAA	2a00:1450:4001:c25::65
    google.com.	300	IN	AAAA	2a00:1450:4001:c25::8b
    google.com.	300	IN	AAAA	2a00:1450:4001:c25::8a
    google.com.	300	IN	AAAA	2a00:1450:4001:c25::71
```

Note: on the lab VM, plain DNS (UDP/TCP port 53) returned `NOERROR` with zero
answers for every AAAA query, even for `ipv6.google.com` and even when sent
straight to `8.8.8.8`. That reply carried the `aa` flag and no EDNS section,
which Google Public DNS does not normally send, so something on the network
path appears to answer (and filter) DNS itself. The records above were therefore
obtained with the same question over HTTPS (DNS-over-HTTPS, port 443), which
that filtering does not touch. Lesson: when a result looks wrong, test another
resolver and another transport before trusting it.


## 3. CNAME (canonical name / alias)
Makes one name an alias of another; the resolver then looks up the target.
**Use case:** `www.example.com` -> `example.com`, or pointing `shop.example.com`
to a SaaS/CDN hostname so the provider can change IPs without you touching DNS.
A CNAME cannot coexist with other records at the same name, and cannot be used
at the zone apex.

```
$ dig www.github.com CNAME +noall +answer
    www.github.com.		5	IN	CNAME	github.com.
```

## 4. MX (mail exchange)
Names the servers that accept e-mail for a domain, with a **priority** (lower
number = tried first). **Use case:** routing company e-mail to Google
Workspace/Microsoft 365, with a backup server at a higher number.

```
$ dig google.com MX +noall +answer
    google.com.		5	IN	MX	10 smtp.google.com.
```

## 5. TXT (free text)
Arbitrary text, used mainly for verification and e-mail security. **Use case:**
SPF (which servers may send mail for the domain), DKIM public keys, DMARC
policy, and domain-ownership proofs for cloud providers.

```
$ dig google.com TXT +noall +answer     (shortened to the first 4 lines)
    google.com.		66	IN	TXT	"onetrust-domain-verification=0d477fe608074e6f9c12bca7826035cc"
    google.com.		66	IN	TXT	"facebook-domain-verification=22rm551cu4k0ab0bxsw536tlds4h95"
    google.com.		66	IN	TXT	"docusign=05958488-4752-4ef2-95eb-aa7ba8a3bd0e"
    google.com.		66	IN	TXT	"onetrust-domain-verification=6d685f1d41a94696ad7ef771f68993e0"
```

## 6. NS (name server)
Lists the servers that are authoritative for a zone. **Use case:** delegation:
the registrar's NS records tell the world which provider (Cloudflare, Route 53,
your own Bind) answers for the domain.

```
$ dig google.com NS +noall +answer
    google.com.		5	IN	NS	ns3.google.com.
    google.com.		5	IN	NS	ns1.google.com.
    google.com.		5	IN	NS	ns2.google.com.
    google.com.		5	IN	NS	ns4.google.com.
```

## 7. SOA (start of authority)
One per zone: the primary name server, the responsible admin (the first `.`
stands for `@`), and the timers that control zone transfers and negative caching.
**Use case:** secondary name servers use the **serial** number to decide whether
to pull a new copy of the zone; resolvers use the last value as the TTL for
"does not exist" answers.

```
$ dig google.com SOA +noall +answer
    google.com.		5	IN	SOA	ns1.google.com. dns-admin.google.com. 1049791880 900 900 1800 60
```

SOA fields in order: primary NS, admin mailbox, serial, refresh, retry, expire,
negative-cache TTL.

---

## Summary table

| Type | Maps | Typical use |
|---|---|---|
| A | name -> IPv4 | website/server address |
| AAAA | name -> IPv6 | IPv6 reachability |
| CNAME | name -> name | aliases, CDN/SaaS hostnames |
| MX | domain -> mail server + priority | e-mail routing |
| TXT | name -> text | SPF, DKIM, DMARC, verification |
| NS | zone -> name servers | delegation |
| SOA | zone -> admin and timers | zone transfer and caching control |

## Quick commands

```
dig example.com A +short                 # only the answer data
dig example.com ANY +noall +answer       # many resolvers now refuse ANY (RFC 8482)
dig @8.8.8.8 example.com A               # ask a specific resolver
dig +trace example.com                   # follow delegation from the root servers
nslookup -type=MX example.com            # same idea with nslookup
```
