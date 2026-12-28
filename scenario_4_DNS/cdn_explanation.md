# CDN and Caching

Scenario 4 / Q4.3. The header captures below are real output from the lab VM.

## 1. What a CDN is and what it does

A **Content Delivery Network** is a geographically distributed set of cache servers
(edge servers, in Points of Presence) placed in front of your **origin server**.
Users connect to a nearby edge. The edge answers from its cache, or fetches the object
from the origin once, stores it, and serves later requests itself.

Besides caching static files, CDNs usually also provide: TLS termination close to the
user, HTTP/2 and HTTP/3, compression, DDoS absorption and a web application firewall,
load balancing and failover between origins, and routing of users to the closest edge.

## 2. How a CDN reduces latency

1. **Shorter distance.** Light in fibre covers roughly 200 km per millisecond. Frankfurt
   to New York is about 6,200 km, so the round trip cannot be below roughly 60 ms, and
   real paths are slower. A page needs several round trips (TCP handshake, TLS handshake,
   the request itself), so distance is paid several times. An edge in the same region cuts
   each round trip to a few milliseconds.
   *Measured here:* the TCP connect to the CDN edge took about 6 ms.
2. **Cache hits skip the origin.** The object is already at the edge, so no trip to a
   possibly overloaded or distant origin is needed.
3. **Routing to the closest edge.** CDNs use anycast (the same IP is announced from many
   locations and the network picks the nearest) or GeoDNS.
   *Observed here:* `cdn.jsdelivr.net` resolved to `104.16.179.112` and `104.16.180.112`,
   answered with `server: cloudflare`, and the `cf-ray` value ended in `FRA` (Frankfurt).
4. **Efficient edge-to-origin connections.** The edge keeps warm, persistent connections
   to the origin and can merge many identical requests into one origin fetch.
5. **Less load on the origin.** Fewer requests reach it, so it stays fast under spikes.

## 3. Origin server vs edge server

| | Origin server | Edge server |
|---|---|---|
| Role | Holds the authoritative content and application logic | Serves cached copies close to users |
| Location | Usually one or a few places | Hundreds of locations worldwide |
| Content | The source of truth | A copy that expires (TTL) or is purged |
| Load | All cache misses and dynamic requests | Most traffic |
| Failure impact | Cache misses fail; cached content may still be served | Users are routed to another edge |

Many CDNs add a middle layer, an **origin shield** (second-tier cache), so that several
edges ask the shield rather than the origin when they miss.

## 4. Proving CDN use with curl (response headers)

A CDN reveals itself through headers added to the response:

| Header | Meaning |
|---|---|
| `Age` | Seconds the object has been in the cache |
| `Cache-Control` | How long caches may keep it (`max-age`, `s-maxage` for shared caches, `immutable`) |
| `CF-Cache-Status` / `CF-Ray` | Cloudflare: HIT or MISS, and request id plus the edge city code |
| `X-Cache`, `X-Cache-Hits` | Varnish/Fastly-style: HIT or MISS per layer, and hit counter |
| `X-Served-By` | Which cache node answered (the code is an airport-like city code) |
| `Via` | Proxies the request passed through |

### 4.1 cdnjs (Cloudflare)

```
$ curl -sI https://cdnjs.cloudflare.com/ajax/libs/jquery/3.6.0/jquery.min.js
HTTP/2 200
cf-cache-status: HIT
age: 2835674
cache-control: no-transform, public, s-maxage=30672000, max-age=30672000, immutable
x-cdnjs-cache: HIT
server: cloudflare
cf-ray: a70ca6d8cb45d372-FRA
```

Reading: `HIT` means the edge answered without contacting the origin. `Age` of
2,835,674 s is about 33 days in cache. `s-maxage=30672000` is about 355 days, and
`immutable` says the content never changes: a version-pinned library file is the ideal
case for caching. `FRA` in `cf-ray` shows the edge that served us is in Frankfurt.

### 4.2 jQuery CDN (Varnish, two layers)

```
$ curl -sI https://code.jquery.com/jquery-3.6.0.min.js
HTTP/2 200
server: nginx
etag: "28feccc0-15d9d"
cache-control: public, max-age=31536000, stale-while-revalidate=604800
via: 1.1 varnish, 1.1 varnish
age: 936104
x-served-by: cache-lga21931-LGA, cache-fra-etou8220137-FRA
x-cache: MISS, HIT
x-cache-hits: 0, 1008
```

Reading (my interpretation of these Fastly/Varnish-style headers): the request passed two
cache layers (`via` lists two varnish hops, `x-served-by` two nodes: LGA is the New York
area and FRA is Frankfurt). The pairs `MISS, HIT` and `0, 1008` are consistent with a copy
that was originally fetched through the first-tier node, and a Frankfurt node, closest to
us, that holds the copy and has served it 1,008 times. `server: nginx` is probably the
origin's software, carried along in the cached headers. `stale-while-revalidate` lets the
cache serve a slightly outdated copy while it refreshes in the background.

### 4.3 The exercise hint URL (jsDelivr): HEAD versus GET

```
$ curl -sI https://cdn.jsdelivr.net/npm/jquery@3.6.0/dist/jquery.min.js      (HEAD request)
HTTP/2 403
server: cloudflare
cf-ray: a70ca6d549bf18d4-FRA

$ curl -s -o /dev/null -D - https://cdn.jsdelivr.net/npm/jquery@3.6.0/dist/jquery.min.js   (GET, headers only)
HTTP/2 200
age: 101189
x-served-by: cache-fra-etou8220144-FRA
x-cache: HIT
```

The same URL answered `403 Forbidden` to a HEAD request (`curl -I`) and `200` to a normal GET.
So the exercise hint `curl -I` does not work for this URL from this VM. We did not find out
why (a rule in front of the CDN that blocks HEAD is one possibility, but that is a guess). The
GET shows the expected CDN evidence: `x-cache: HIT`, an `Age` of about 28 hours, and a
Frankfurt cache node. Lesson: when a header check fails, try another HTTP method before
concluding anything about the site.

### 4.4 Live cache experiments

Header lines end with a carriage return, so the commands below strip it with `tr -d '\r'`.

Experiment A: does the cache copy age? Three requests, about two seconds apart, to the cdnjs file:

```
for i in 1 2 3; do curl -sI https://cdnjs.cloudflare.com/ajax/libs/jquery/3.6.0/jquery.min.js \
  | grep -iE '^(cf-cache-status|age)' | tr -d '\r' | tr '\n' ' '; echo; sleep 2; done

cf-cache-status: HIT age: 2835852
cf-cache-status: HIT age: 2835854
cf-cache-status: HIT age: 2835857
```

`Age` keeps increasing and every answer is a `HIT`: the same stored copy is served repeatedly
and never refetched from the origin.

Experiment B: does a unique query string force a cache miss? We expected `MISS` then `HIT`.

```
u="https://cdnjs.cloudflare.com/ajax/libs/jquery/3.6.0/jquery.min.js?lab=$RANDOM$RANDOM"

cf-cache-status: HIT age: 2835859
cf-cache-status: HIT age: 2835861
```

Both answers were `HIT` and `Age` continued the sequence of experiment A, so this CDN
served the same cached object despite the new query string. The expectation was wrong:
for this host the query string is evidently not part of the cache key. Other CDNs and
configurations do include it (a classic way to bypass a cache, and a classic cause of
cache fragmentation), so cache-key behaviour must be checked per service.

## 5. How to tell whether a site uses a CDN

1. Response headers as above (`CF-*`, `X-Cache`, `X-Served-By`, `Via`, `Age`).
2. DNS: `dig cdn.example.com CNAME` often points to a CDN hostname.
3. The IP address belongs to a CDN network (`whois <ip>`), or is anycast.
4. The same name answers with different IPs from different locations.

## 6. Trade-offs

- **Stale content:** cached copies must be purged or versioned (file names with a version
  or hash, as the pinned jQuery files do).
- **Cache keys:** query strings, cookies and headers can fragment or bypass the cache.
- **Dynamic and personalised pages** are hard to cache and need careful rules.
- **Dependency and privacy:** the provider sees your traffic, and an outage there is your outage.
- **Security:** use Subresource Integrity (`integrity="sha384-..."`) when loading scripts
  from a third-party CDN, so a tampered file is rejected by the browser.
