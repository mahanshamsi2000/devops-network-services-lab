# DNS and CDN Comparison

## 1. What is DNS?

DNS (Domain Name System) translates human-readable domain names
into IP addresses.

For example:

www.example.com -> 203.0.113.10

DNS allows clients to locate servers without remembering IP
addresses.

### Common DNS Record Types

| Record | Purpose | Example |
|---|---|---|
| A | Maps a name to an IPv4 address | www.example.com -> 192.0.2.10 |
| AAAA | Maps a name to an IPv6 address | www.example.com -> 2001:db8::10 |
| CNAME | Creates an alias for another hostname | ftp.example.com -> www.example.com |
| MX | Identifies mail servers | example.com -> mail.example.com |
| NS | Identifies authoritative name servers | example.com -> ns1.example.com |
| TXT | Stores text information, often for verification | SPF or domain verification |
| SOA | Stores zone authority and timing information | Primary DNS server and serial |

## 2. What is a CDN?

A Content Delivery Network (CDN) is a geographically distributed
network of servers that delivers content to users from locations
closer to them.

A CDN commonly caches:
- Images
- CSS and JavaScript files
- Videos
- Other static assets
- Cacheable API responses

Examples of CDN providers include Cloudflare, Akamai and Amazon
CloudFront.

## 3. DNS vs CDN

| Feature | DNS | CDN |
|---|---|---|
| Main purpose | Name resolution | Content delivery |
| Main function | Resolves domain names | Caches and serves content |
| Components | Resolvers, records, name servers | Edge servers, caches, origin servers |
| Performance benefit | Helps locate services | Reduces latency and origin load |
| Caching | DNS response caching | Content caching |
| Typical use | Domain-to-IP resolution | Faster website and media delivery |

DNS and CDN are complementary technologies, not alternatives.

## 4. How DNS and CDN Work Together

A typical request flow:

1. A user requests www.example.com.
2. The client or resolver performs DNS resolution.
3. DNS returns an address associated with the CDN.
4. The client connects to a suitable CDN edge location.
5. The edge server checks its cache.
6. If content is cached, it is returned to the user.
7. If content is not cached, the CDN may retrieve it from the origin.
8. The CDN can cache the response according to its cache policy.

DNS-based traffic steering can help direct users to suitable
CDN locations, but DNS alone does not deliver or cache content.

## 5. DNS Caching and TTL

TTL (Time To Live) specifies how long a DNS response may be
cached by resolvers.

A shorter TTL:
- Allows DNS changes to be observed sooner.
- Can increase DNS query frequency.

A longer TTL:
- Reduces repeated DNS lookups.
- Can make changes take longer to propagate through caches.

DNS TTL and CDN content-cache lifetime are different settings.

## 6. DNS-Based Load Balancing

DNS can return different IP addresses for the same hostname.
This can distribute clients across multiple servers.

Common approaches include:
- Round-robin DNS.
- GeoDNS.
- Latency-based DNS routing.
- Health-aware DNS responses.

DNS-based load balancing is not a replacement for a dedicated
load balancer. DNS caching and client resolver behavior can
affect how quickly traffic distribution changes.

## 7. CDN Advantages

- Lower latency for users far from the origin server.
- Reduced bandwidth usage at the origin.
- Better handling of traffic spikes.
- Improved availability when configured with multiple edge
  locations and suitable origin protection.
- Reduced load on the origin infrastructure.

## 8. CDN Limitations

- Additional service cost.
- Cache invalidation can be difficult.
- Dynamic or personalized content may not be cacheable.
- Incorrect cache rules can expose private or stale content.
- The CDN introduces another infrastructure dependency.

## 9. Practical Use Cases

| Scenario | Suitable technology |
|---|---|
| Resolving a website hostname | DNS |
| Finding a mail server | DNS MX record |
| Serving static files globally | CDN |
| Reducing image delivery latency | CDN |
| Directing users to regional endpoints | GeoDNS or CDN routing |
| Distributing traffic between application servers | Load balancer, optionally DNS |

## 10. Lab Implementation

In this lab, BIND9 was installed on Ubuntu 22.04 and configured
as an authoritative DNS server for the local zone devops.test.

Implemented records:
- A record for devops.test.
- A record for www.devops.test.
- A record for api.devops.test.
- A record for mail.devops.test.
- MX record for devops.test.
- CNAME record for ftp.devops.test.

The DNS server listens only on localhost and recursion is disabled.
This is a local demonstration, not a public DNS deployment.

The zone uses TEST-NET documentation IP addresses. These addresses
are examples and do not represent reachable production servers.

Automated tests verified all six records and confirmed that
recursive queries are refused.

Test result:
- Passed: 7
- Failed: 0

A CDN was not deployed in this lab. CDN behavior and its
relationship with DNS are explained conceptually above.
