# Scenario 6 - Network Monitoring and Logging

## Overview

This scenario implements three practical network monitoring tools:

1. Network monitoring and bandwidth measurement.
2. Network log analysis and suspicious event detection.
3. A terminal-based network status dashboard.

The scripts are designed for Ubuntu Linux.

## Requirements

Required commands and tools:

- iproute2 (`ip`, `ss`)
- iftop
- awk
- grep
- systemd journal utilities (optional)
- Bash
- sudo privileges

Install the main tools if they are missing:

```bash
sudo apt update
sudo apt install iproute2 iftop iputils-ping dnsutils -y
```

## 6.1 Network Monitoring

File: `network_monitor.sh`

Run:

```bash
./scenario_6_Monitoring/network_monitor.sh
```

Optional environment variables:

```bash
INTERFACE=ens33 INTERVAL=5 \
./scenario_6_Monitoring/network_monitor.sh
```

For a single monitoring cycle:

```bash
MONITOR_CYCLES=1 \
./scenario_6_Monitoring/network_monitor.sh
```

Features:

- Reads interface byte counters from `/proc/net/dev`.
- Measures received and transmitted traffic.
- Counts active TCP/UDP sockets using `ss`.
- Uses iftop to observe remote IP peers.
- Appends timestamped measurements to `monitoring_log.txt`.

### Bandwidth calculation

The script calculates approximate throughput from the difference
between interface counters before and after the sampling interval.

Download Mbps:

`(RX_after - RX_before) * 8 / interval_seconds / 1,000,000`

Upload Mbps:

`(TX_after - TX_before) * 8 / interval_seconds / 1,000,000`

RX represents received bytes; TX represents transmitted bytes.

The top IP section lists up to five distinct remote peers observed
in the iftop sample. It should not be interpreted as a complete
historical ranking of all network traffic.

### Permissions

iftop normally requires elevated privileges to capture traffic.
The script requests sudo authentication before monitoring begins.

Stop continuous monitoring with `Ctrl+C`.

## 6.2 Log Analysis

File: `analyze_logs.sh`

Run:

```bash
./scenario_6_Monitoring/analyze_logs.sh
```

Output:

`log_analysis_report.txt`

Features:

- Scans available network-related logs under `/var/log`.
- Supports regular and gzip-compressed log files.
- Extracts recent network-related events.
- Extracts IP addresses from relevant source/destination fields.
- Identifies suspicious SSH authentication and firewall events.
- Reports IP addresses with three or more matching events.

The analysis uses filters for network services, SSH and firewall
events. It does not classify every warning or error as malicious.

### Interpreting suspicious events

A repeated failed-authentication warning is an indicator for
investigation, not proof of an attack.

The lab report contains failed SSH authentication events from
127.0.0.1. This is the local loopback address, so those events
must not be described as attacks originating from the Internet.

Log availability depends on system configuration, log rotation,
permissions and enabled services.

## 6.3 Network Dashboard

File: `dashboard.sh`

Run:

```bash
./scenario_6_Monitoring/dashboard.sh
```

The dashboard refreshes every 10 seconds.

It displays:

- Network interfaces and assigned IP addresses.
- Active TCP/UDP socket count and sample connections.
- Listening TCP/UDP ports and associated processes.
- Configured DNS servers and local resolver information.
- The latest five entries from `/var/log/syslog`.

Stop the dashboard with `Ctrl+C`.

The dashboard uses sudo to display process information for
listening sockets and to read protected log files when necessary.

## Output files

| File | Purpose |
|------|---------|
| `network_monitor.sh` | Bandwidth and peer monitoring |
| `monitoring_log.txt` | Recorded monitoring measurements |
| `analyze_logs.sh` | Network log analysis |
| `log_analysis_report.txt` | Generated log analysis report |
| `dashboard.sh` | Live terminal dashboard |
| `dashboard_screenshot.txt` | Sample dashboard output and explanation |
| `monitoring_guide.md` | Usage and technical documentation |

## Security and operational notes

- Run monitoring scripts only on systems you are authorized to inspect.
- Packet capture may require elevated privileges.
- Log files can contain sensitive information; review them before sharing.
- Monitoring results are snapshots and may change between runs.
- The scripts do not automatically block IP addresses or modify firewall rules.

## Verification

The following checks were performed during the lab:

- Bash syntax checks for all three scripts.
- ShellCheck static analysis with no remaining warnings.
- Network traffic observation during generated HTTP downloads.
- Log analysis against available system and authentication logs.
- Dashboard execution showing interfaces, connections, ports, DNS and logs.
