#!/usr/bin/env bash
set -Eeuo pipefail

OUTPUT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/network_performance_diagnosis.txt"
DNS_DOMAIN="example.com"
MTU_TARGET="8.8.8.8"
SERVERS=("1.1.1.1" "8.8.8.8" "9.9.9.9")
FINDINGS=()

for cmd in ping dig ip awk date grep tee; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: Required command not found: $cmd" >&2
        exit 1
    }
done

ROUTE_INFO=$(ip route get "$MTU_TARGET" 2>/dev/null | awk '{$1=$1; print}' || true)

INTERFACE=$(awk '{
    for (i=1; i<=NF; i++) {
        if ($i=="dev") {
            print $(i+1)
            exit
        }
    }
}' <<< "$ROUTE_INFO")

if [[ -z "$INTERFACE" ]]; then
    echo "ERROR: Could not determine the network interface." >&2
    exit 1
fi

INTERFACE_MTU=$(ip -o link show dev "$INTERFACE" |
    awk '{
        for (i=1; i<=NF; i++) {
            if ($i=="mtu") {
                print $(i+1)
                exit
            }
        }
    }')

{
    echo "NETWORK PERFORMANCE DIAGNOSIS"
    echo "=============================="
    echo "Date: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Interface: $INTERFACE"
    echo "Route: $ROUTE_INFO"
    echo "Interface MTU: $INTERFACE_MTU bytes"
    echo

    echo "1. LATENCY AND PACKET LOSS"
    echo "--------------------------"

    for server in "${SERVERS[@]}"; do
        echo
        echo "Target: $server"

        PING_OUTPUT=$(ping -n -c 10 -W 2 "$server" 2>&1 || true)

        LOSS=$(awk -F',' '
            /packet loss/ {
                for (i=1; i<=NF; i++) {
                    if ($i ~ /packet loss/) {
                        gsub(/[^0-9.]/, "", $i)
                        print $i
                        exit
                    }
                }
            }
        ' <<< "$PING_OUTPUT")

        AVG=$(awk -F' = ' '
            /^rtt|^round-trip/ {
                split($2, values, "/")
                print values[2]
                exit
            }
        ' <<< "$PING_OUTPUT")

        LOSS="${LOSS:-N/A}"
        AVG="${AVG:-N/A}"

        echo "Packet loss: ${LOSS}%"
        echo "Average latency: ${AVG} ms"
        if [[ "$LOSS" == "N/A" || "$AVG" == "N/A" ]]; then
            FINDINGS+=("No reply from $server: check connectivity or ICMP filtering.")
        else
            awk -v l="$LOSS" 'BEGIN {exit !(l > 0)}' && FINDINGS+=("Packet loss ${LOSS}% to $server.")
            awk -v a="$AVG" 'BEGIN {exit !(a > 100)}' && FINDINGS+=("High latency to $server: ${AVG} ms (> 100 ms).")
        fi

        if [[ "$LOSS" != "N/A" ]]; then
            if awk -v loss="$LOSS" 'BEGIN {exit !(loss > 0)}'; then
                echo "Assessment: Packet loss detected."
            else
                echo "Assessment: No packet loss detected."
            fi
        else
            echo "Assessment: Packet loss result unavailable."
        fi
    done

    echo
    echo "2. DNS RESOLUTION TIME"
    echo "----------------------"

    DNS_OUTPUT=$(dig +time=3 +tries=1 +stats "$DNS_DOMAIN" A 2>&1 || true)

    DNS_STATUS=$(awk '{
        for (i=1; i<NF; i++) {
            if ($i=="status:") {
                gsub(/[^A-Z]/, "", $(i+1))
                print $(i+1)
                exit
            }
        }
    }' <<< "$DNS_OUTPUT")

    DNS_TIME=$(awk '/Query time:/ {print $4; exit}' <<< "$DNS_OUTPUT")

    DNS_STATUS="${DNS_STATUS:-UNKNOWN}"
    DNS_TIME="${DNS_TIME:-N/A}"

    echo "Domain: $DNS_DOMAIN"
    echo "DNS status: $DNS_STATUS"
    echo "DNS query time: ${DNS_TIME} ms"

    echo
    echo "3. MTU CHECK"
    echo "------------"

    echo "Interface: $INTERFACE"
    echo "Configured MTU: $INTERFACE_MTU bytes"
    echo "Testing 1472-byte IPv4 ICMP payload to $MTU_TARGET"

    MTU_OUTPUT=$(ping -4 -n -M "do" -s 1472 -c 2 -W 2 "$MTU_TARGET" 2>&1 || true)

    if grep -q 'bytes from' <<< "$MTU_OUTPUT"; then
        echo "Result: 1472-byte payload succeeded."
        echo "Path supports at least 1500 bytes with standard IPv4 headers."
    elif grep -qiE 'message too long|frag needed|packet needs to be fragmented' <<< "$MTU_OUTPUT"; then
        echo "Result: Fragmentation required or path MTU is smaller than 1500."
    else
        echo "Result: MTU probe inconclusive."
        echo "ICMP filtering may affect this test."
    fi

    echo
    echo "4. IDENTIFIED BOTTLENECKS"
    echo "-------------------------"
    if [[ "$DNS_STATUS" != "NOERROR" ]]; then
        FINDINGS+=("DNS resolution failed (status $DNS_STATUS).")
    elif [[ "$DNS_TIME" != "N/A" ]] && (( DNS_TIME > 100 )); then
        FINDINGS+=("Slow DNS: ${DNS_TIME} ms (> 100 ms).")
    fi
    if ! grep -q 'bytes from' <<< "$MTU_OUTPUT"; then
        FINDINGS+=("1500-byte MTU probe failed: possible MTU problem or ICMP filtering.")
    fi
    if ((${#FINDINGS[@]} == 0)); then
        echo "No bottleneck detected by these tests."
    else
        printf '* %s\n' "${FINDINGS[@]}"
    fi
    echo
    echo "5. HOW TO INTERPRET"
    echo "------------------------------"
    echo "- Packet loss across multiple targets may indicate a local or upstream issue."
    echo "- Loss to only one target may be destination-specific or ICMP filtering."
    echo "- High DNS time with normal IP connectivity may indicate a DNS issue."
    echo "- High latency across all targets may indicate congestion or routing problems."
    echo "- MTU probe failure alone does not prove an MTU problem."
    echo "- Check gateway, routing, firewall and interface errors if problems persist."

    echo
    echo "6. SUMMARY"
    echo "----------"
    echo "Interface: $INTERFACE"
    echo "Interface MTU: $INTERFACE_MTU bytes"
    echo "Latency targets tested: ${#SERVERS[@]}"
    echo "DNS domain: $DNS_DOMAIN"
    echo "DNS status: $DNS_STATUS"
    echo "DNS query time: ${DNS_TIME} ms"
    echo "MTU destination: $MTU_TARGET"
    echo
    echo "Diagnosis is indicative, not definitive."
    echo "ICMP filtering and rate limiting can affect results."

} | tee "$OUTPUT"

echo
echo "Report saved to: $OUTPUT"
