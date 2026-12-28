#!/usr/bin/env bash
set -Eeuo pipefail

# Auto-detect the interface of the default route (override: INTERFACE=eth0 ./network_monitor.sh)
INTERFACE="${INTERFACE:-$(ip route show default 2>/dev/null | awk '/^default/ {print $5; exit}' || true)}"
if [[ -z "${INTERFACE}" ]]; then
    echo "ERROR: cannot detect the network interface; run: INTERFACE=<name> $0" >&2
    exit 1
fi
INTERVAL="${INTERVAL:-5}"
LOG_FILE="${LOG_FILE:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/monitoring_log.txt}"
MONITOR_CYCLES="${MONITOR_CYCLES:-0}"

for cmd in ip awk ss iftop date; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: Required command not found: $cmd" >&2
        exit 1
    }
done

ip link show "$INTERFACE" >/dev/null 2>&1 || {
    echo "ERROR: Network interface not found: $INTERFACE" >&2
    exit 1
}

if ! sudo -v; then
    echo "ERROR: sudo authentication failed." >&2
    exit 1
fi

mkdir -p "$(dirname "$LOG_FILE")"

read_counters() {
    awk -v iface="${INTERFACE}:" '$1 == iface {
        print $2, $10
        found=1
    }
    END {
        if (!found) exit 1
    }' /proc/net/dev
}

extract_top_ips() {
    awk '
        /=>/ {
            local_ip = $2
            next
        }
        /<=/ {
            remote_ip = $1
            if (remote_ip ~ /^[0-9a-fA-F:.]+$/ &&
                remote_ip != local_ip) {
                print remote_ip
            }
            local_ip = ""
        }
    ' "$1" | awk '!seen[$0]++' | head -n 5
}

echo "Network monitoring started."
echo "Interface: $INTERFACE"
echo "Interval: ${INTERVAL} seconds"
echo "Log file: $LOG_FILE"
echo "Press Ctrl+C to stop."
echo

cycle=0

while (( MONITOR_CYCLES == 0 || cycle < MONITOR_CYCLES )); do
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    read -r rx_before tx_before < <(read_counters)

    if ! sudo -n iftop -t -s "$INTERVAL" -n -N \
        -i "$INTERFACE" 2>&1 | tee /tmp/network_monitor_iftop.txt >/dev/null; then
        echo "ERROR: iftop failed. Check permissions and interface." >&2
        exit 1
    fi

    read -r rx_after tx_after < <(read_counters)

    download_rate=$(awk -v a="$rx_before" -v b="$rx_after" \
        -v t="$INTERVAL" 'BEGIN {
            printf "%.2f", (b-a)*8/t/1000000
        }')

    upload_rate=$(awk -v a="$tx_before" -v b="$tx_after" \
        -v t="$INTERVAL" 'BEGIN {
            printf "%.2f", (b-a)*8/t/1000000
        }')

    connections=$(ss -H -ntu | wc -l | tr -d ' ')

    top_ips=$(extract_top_ips /tmp/network_monitor_iftop.txt)
    if [[ -z "$top_ips" ]]; then
        top_ips="No remote IP traffic observed"
    fi

    {
        echo "=================================================="
        echo "Timestamp: $timestamp"
        echo "Interface: $INTERFACE"
        echo "Download rate: ${download_rate} Mbps"
        echo "Upload rate: ${upload_rate} Mbps"
        echo "RX bytes: $rx_after"
        echo "TX bytes: $tx_after"
        echo "Active TCP/UDP sockets: $connections"
        echo "Top 5 observed remote IPs:"
        printf '%s\n' "$top_ips"
    } | tee -a "$LOG_FILE"

    ((cycle+=1))
done

rm -f /tmp/network_monitor_iftop.txt
echo "Monitoring finished."
