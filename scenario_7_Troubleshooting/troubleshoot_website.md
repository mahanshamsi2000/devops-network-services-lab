# Website Troubleshooting Guide

## Scenario

A user cannot access `https://example.com`.

The purpose of this guide is to identify whether the problem is
caused by the local network, IP configuration, DNS, routing,
firewall, or the remote web application.

Troubleshooting should proceed layer by layer. Record command
outputs and compare results before changing configurations.

## Step 1 - Check the physical and link connection

Commands:

```bash
ip link show
ip -brief link
```

Check:
- The network interface should be present.
- The interface should normally be in the UP state.
- For a physical machine, check the Ethernet cable, Wi-Fi
  connection, access point and switch link indicators.

Possible causes:
- Disconnected Ethernet cable.
- Wi-Fi disconnected.
- Disabled network interface.
- Switch or access point failure.

Solutions:
- Reconnect the cable or Wi-Fi.
- Enable the interface using `sudo ip link set INTERFACE up`.
- Check the switch, router or access point.
- On a virtual machine, verify its virtual network adapter settings.

Note: `lo` is the loopback interface and does not provide external
network connectivity.

## Step 2 - Check IP configuration

Commands:

```bash
ip -brief address
ip route
```

Check:
- The interface has a valid IP address.
- The subnet and prefix are appropriate for the network.
- A default route exists when Internet access is expected.

Possible causes:
- No IP address assigned.
- Incorrect static IP or subnet.
- DHCP server unavailable.
- Duplicate IP address.
- Missing default gateway.

Solutions:
- Renew the DHCP lease:
  `sudo dhclient -r INTERFACE && sudo dhclient INTERFACE`
- Correct the static IP and subnet configuration.
- Check DHCP service and router configuration.
- Configure the correct default gateway.

Use the actual interface name instead of `INTERFACE`.

## Step 3 - Check local gateway connectivity

Commands:

```bash
ip route
ping -c 4 DEFAULT_GATEWAY
```

Replace `DEFAULT_GATEWAY` with the gateway shown by `ip route`.

Possible causes:
- Gateway is down.
- Incorrect gateway address.
- Local subnet or Wi-Fi problem.
- Firewall blocks ICMP.

Solutions:
- Verify the gateway address and subnet.
- Check router availability and local connectivity.
- Check local firewall rules.
- If ICMP is blocked, test another protocol before concluding
  that the gateway is unreachable.

## Step 4 - Check Internet reachability

Commands:

```bash
ping -c 4 1.1.1.1
ping -c 4 8.8.8.8
ip route get 1.1.1.1
```

Possible causes:
- No upstream Internet connection.
- Missing or incorrect default route.
- Router or ISP outage.
- Outbound traffic blocked.
- ICMP filtering.

Solutions:
- Check the router's WAN connection.
- Correct the default route.
- Contact the network or ISP administrator if the upstream
  connection is unavailable.
- Compare ping results with an HTTPS request because ICMP
  traffic may be filtered.

## Step 5 - Check DNS resolution

Commands:

```bash
resolvectl status
dig example.com
nslookup example.com
getent ahosts example.com
```

Possible causes:
- DNS server unavailable.
- Incorrect DNS server configuration.
- DNS query blocked on UDP or TCP port 53.
- Incorrect local resolver configuration.
- Temporary DNS outage.

Solutions:
- Verify DNS servers with `resolvectl status`.
- Test another approved DNS resolver.
- Correct DNS configuration through NetworkManager or the
  system's network configuration.
- Check firewall rules for DNS traffic.
- Clear the local resolver cache when appropriate:
  `sudo resolvectl flush-caches`

A successful DNS lookup confirms name resolution, not that
the website itself is reachable.

## Step 6 - Check routing to the destination

Commands:

```bash
ip route get "$(dig +short example.com A | head -n 1)"
tracepath example.com
```

If `tracepath` is unavailable, an alternative is:

```bash
traceroute example.com
```

Possible causes:
- Missing route.
- Incorrect gateway.
- Upstream router failure.
- Routing loop or network filtering.
- Intermediate devices do not respond to trace probes.

Solutions:
- Correct local routing and default gateway settings.
- Check upstream router routes.
- Contact the network administrator or ISP for external
  routing problems.

A missing response from an intermediate hop does not always
mean that the destination is unreachable.

## Step 7 - Check firewall rules

Commands:

```bash
sudo ufw status verbose
sudo nft list ruleset
sudo iptables -L -n -v
```

Possible causes:
- Outbound HTTP/HTTPS traffic blocked.
- DNS traffic blocked.
- Local firewall rules reject packets.
- Corporate firewall or proxy policy blocks the website.

Solutions:
- Review firewall rules and logs.
- Allow only the required traffic according to security policy.
- Check proxy settings and corporate network policies.
- Do not disable the firewall as a troubleshooting shortcut.

## Step 8 - Check the web application and HTTP/TLS service

Commands:

```bash
curl -Iv --connect-timeout 5 https://example.com
curl -I --connect-timeout 5 http://example.com
```

Check:
- TCP connection establishment.
- HTTP response status.
- TLS certificate validity.
- Redirects and server response headers.

Possible causes:
- Remote web server is down.
- Port 443 or 80 is unavailable.
- TLS certificate expired or hostname mismatch.
- HTTP 403, 404 or 5xx response.
- Reverse proxy or application failure.

Solutions:
- Check the server status and service logs if you administer it.
- Verify that the required ports are listening.
- Renew or correctly configure the TLS certificate.
- Correct web server or reverse proxy configuration.
- For a remote server, contact its administrator.

## Diagnostic interpretation

| Observation | Likely area |
|---|---|
| Interface DOWN | Physical/link connection |
| No valid IP | DHCP or IP configuration |
| Gateway unreachable | Local network or gateway |
| Public IP reachable, DNS fails | DNS configuration |
| DNS works, TCP connection fails | Routing, firewall or server |
| TCP works, TLS fails | Certificate or TLS configuration |
| HTTP 5xx | Remote application or server |

## Important notes

- `example.com` is a reserved example domain used for documentation.
- A successful ping does not guarantee that HTTPS works.
- A failed ping does not prove that a host is down because ICMP
  may be filtered.
- Diagnose one layer at a time and avoid changing multiple
  network settings simultaneously.
- Record the original configuration before making changes.
