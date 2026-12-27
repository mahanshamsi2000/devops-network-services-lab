# SSH Tunneling and Port Forwarding

Scenario 5 / Q5.2. SSH can carry other TCP traffic inside its encrypted
connection. This guide explains the three forwarding modes and shows a real
test of each, run on the lab VM.

## Mental model

An SSH tunnel opens a **listening port on one side**, and every connection to
that port is carried through the encrypted SSH session and **connected to a
target on the other side**.

| Mode | Flag | Listening port opens on | Traffic is delivered to |
|---|---|---|---|
| Local | `-L` | the SSH **client** | a target reachable from the **server** |
| Remote | `-R` | the SSH **server** | a target reachable from the **client** |
| Dynamic | `-D` | the SSH **client** (SOCKS proxy) | any target the app asks for, resolved by the **server** |

Common flags: `-N` run no remote command, `-f` go to background, `-v` verbose.
The hostname in `-L`/`-R` targets is resolved **at the far end** of the tunnel:
for `-L` it is the server that resolves it, so `localhost` there means the
server itself.

---

## 1. Local port forwarding (`-L`)

```
ssh -L [bind_addr:]local_port:target_host:target_port user@server
```

Example: reach a service that listens only on the server's loopback.

```
ssh -N -L 8080:localhost:80 user@server
curl http://localhost:8080/        # answered by port 80 on the server
```

Flow: `client:8080 -> [encrypted SSH] -> server -> target_host:target_port`

**Real use case:** a database or admin panel (PostgreSQL 5432, Grafana, a
dashboard) is bound to `127.0.0.1` on a production server and is firewalled
from the internet. Forward it to your laptop and connect with your normal
client, without exposing the port publicly.

**Lab test:**
```
python3 -m http.server 9000 --bind 127.0.0.1      # "internal" service
ssh -f -N -L 18080:127.0.0.1:9000 labserver
curl http://127.0.0.1:18080/                      -> secret internal page
```

---

## 2. Remote port forwarding (`-R`)

```
ssh -R [bind_addr:]remote_port:target_host:target_port user@server
```

Example: expose a development web app running on your laptop through a server.

```
ssh -N -R 9000:localhost:3000 user@server
# on the server:  curl http://localhost:9000/   -> reaches port 3000 on your laptop
```

Flow: `server:9000 -> [encrypted SSH] -> client -> target_host:target_port`

**Real use case:** your laptop is behind NAT or a firewall and cannot receive
incoming connections. A colleague or a webhook sender (GitHub, Stripe) that can
reach the server can then reach your local dev server. Also used to let a
server reach back into a private network (support access).

**Lab test:**
```
ssh -f -N -R 19000:127.0.0.1:9000 labserver
ss -ltn | grep 19000                              -> LISTEN 127.0.0.1:19000
curl http://127.0.0.1:19000/                      -> secret internal page
```

**Security note:** by default the remote port binds to the server's loopback
only. Binding it to all interfaces requires `GatewayPorts yes` (or
`clientspecified`) in the server's `sshd_config`, which exposes your laptop's
service to the network. Leave it off unless you need it.

---

## 3. Dynamic port forwarding (`-D`, SOCKS proxy)

```
ssh -D [bind_addr:]port user@server
```

`-L` forwards **one fixed destination**. `-D` starts a **SOCKS5 proxy** on the
client; the application tells the proxy where it wants to go, so a single
tunnel can reach many destinations.

```
ssh -N -D 1080 user@server
curl --socks5-hostname localhost:1080 http://internal-host/
# browser: set SOCKS5 proxy localhost:1080 (enable "proxy DNS")
```

`--socks5-hostname` (not `--socks5`) sends the hostname to the proxy so DNS is
resolved on the server side, which is what you want for internal names and
avoids DNS leaks.

**Real use case:** browse an internal network (wiki, Jenkins, router pages) or
use a trusted network's exit point from an untrusted one, such as public Wi-Fi,
with one command and no per-service forwarding rules.

**Lab test:**
```
ssh -f -N -D 11080 labserver
curl --socks5-hostname 127.0.0.1:11080 http://127.0.0.1:9000/    -> secret internal page
```

---

## Observed on the lab VM

`ss -ltn` after starting the three tunnels:

```
LISTEN 127.0.0.1:18080    (-L)      LISTEN [::1]:18080
LISTEN 127.0.0.1:11080    (-D)      LISTEN [::1]:11080
LISTEN 127.0.0.1:19000    (-R)      LISTEN [::1]:19000
```

- Each forward listens on **IPv4 and IPv6 loopback**; ssh opens both by default.
- All are bound to **127.0.0.1**, so only local users can use them. To share a
  forward with the network you must bind explicitly (`-L 0.0.0.0:8080:...`),
  which is a deliberate security decision.
- Because client and server were the same machine, `-L` and `-R` both ended at
  the same service. The direction difference is shown in the two-container
  experiment (see `extras/`).

---

## Operational notes

| Topic | Advice |
|---|---|
| Keep a tunnel alive | `-o ServerAliveInterval=60`, or `autossh` to reconnect automatically |
| Fail loudly | `-o ExitOnForwardFailure=yes` so ssh exits if the port is already taken |
| Jump through a bastion | `ssh -J bastion user@internal` (ProxyJump) |
| Clean up | tunnels started with `-f` keep running; find with `pgrep -af "ssh -f -N"` |
| Policy | `AllowTcpForwarding no` in `sshd_config` disables all forwarding |

### Security considerations

- A tunnel bypasses network firewalls: anyone who can SSH in can reach whatever
  the server can reach. Restrict with `AllowTcpForwarding`, `PermitOpen` and
  per-key options (`restrict`, `permitopen=` in `authorized_keys`).
- Never publish forwarded ports on `0.0.0.0` without authentication on the
  service behind them.
- Tunnels are legitimate admin tools but are also used for data exfiltration,
  so SSH forwarding should be monitored and restricted in production.

---

## Proof with two hosts (direction of -L, -R and -D)

On a single machine `-L` and `-R` look identical, so the direction was verified with
two Docker containers on a private network (`client` and `server`), each with its own
loopback. Reproduce with `extras/ssh_tunnel_lab/run_lab.sh`; full output is stored in
`extras/ssh_tunnel_lab/lab_output.txt`.

| Tunnel | Listening port opened on | Reply received | Listener on the other host? |
|---|---|---|---|
| `-L 18080:127.0.0.1:9000` | client | `SERVER-SIDE internal page` | No (server has no port 18080) |
| `-R 19000:127.0.0.1:3000` | server | `CLIENT-SIDE dev app` | No (client has no port 19000) |
| `-D 11080` | client (SOCKS) | both pages, one proxy port | n/a |

Takeaways: the listening port always opens where the `ssh` command is typed for `-L`/`-D`
and on the remote side for `-R`; the target is always resolved at the opposite end.
Tunnels can be chained (the `-D` proxy reached the `-R` port on the server).
