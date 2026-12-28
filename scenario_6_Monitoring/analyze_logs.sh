#!/usr/bin/env bash
set -Eeuo pipefail

REPORT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/log_analysis_report.txt"
TMP_ALL=$(mktemp)
TMP_NETWORK=$(mktemp)
TMP_FAILED=$(mktemp)
trap 'rm -f "$TMP_ALL" "$TMP_NETWORK" "$TMP_FAILED"' EXIT

for cmd in grep awk tail sort find date zcat; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: Required command not found: $cmd" >&2
        exit 1
    }
done

sudo -v

mapfile -t LOG_FILES < <(
    sudo find /var/log -maxdepth 1 -type f \
        \( -name 'syslog*' -o -name 'kern.log*' \
        -o -name 'auth.log*' -o -name 'ufw.log*' \
        -o -name 'daemon.log*' \) \
        -printf '%T@ %p\n' 2>/dev/null |
    sort -n | cut -d' ' -f2-
)

if ((${#LOG_FILES[@]} == 0)); then
    echo "ERROR: No relevant log files found." >&2
    exit 1
fi

for file in "${LOG_FILES[@]}"; do
    if [[ "$file" == *.gz ]]; then
        sudo zcat -- "$file" 2>/dev/null || true
    else
        sudo cat -- "$file" 2>/dev/null || true
    fi
done > "$TMP_ALL"

NETWORK_PATTERN='(DHCP|dhclient|systemd-resolved|DNS server|e1000:|ens[0-9]+:|eth[0-9]+:|wlan[0-9]+:|NetworkManager|sshd\[|UFW BLOCK|iptables|nftables|link is (Up|Down)|network unreachable|No route to host)'

grep -Ei "$NETWORK_PATTERN" "$TMP_ALL" | grep -v " sudo:" > "$TMP_NETWORK" || true

FAILED_PATTERN='sshd.*(Failed password|Invalid user|authentication failure)|pam_unix\(sshd:auth\): authentication failure|UFW BLOCK'

grep -Ei "$FAILED_PATTERN" "$TMP_ALL" | grep -E "sshd\[|pam_unix\(sshd:auth\)|UFW BLOCK" | grep -v " sudo:" > "$TMP_FAILED" || true

# Lines from different files are not in time order: sort by timestamp and drop
# duplicates, so "tail" really returns the newest events.
# Syslog stamps have no year: a month later than the current one is last year.
sort_by_time() {
    awk -v now="$(date +%-m)" -v year="$(date +%Y)" '
    seen[$0]++ { next }
    /^[0-9]{4}-/ { print $1 "\t" $0; next }
    {
        m = (index("JanFebMarAprMayJunJulAugSepOctNovDec", $1) + 2) / 3
        printf "%04d-%02d-%02dT%s\t%s\n", (m > now ? year - 1 : year), m, $2, $3, $0
    }' "$1" | LC_ALL=C sort -s -t $'\t' -k1,1 | cut -f2-
}

for f in "$TMP_NETWORK" "$TMP_FAILED"; do
    sort_by_time "$f" > "$TMP_ALL"
    cp "$TMP_ALL" "$f"
done

extract_ips() {
    awk '
    {
        for (i=1; i<=NF; i++) {
            field=$i
            if (field == "from" || field == "SRC=" || field == "DST=" ||
                field == "src=" || field == "dst=") {
                value=$(i+1)
                gsub(/[^0-9.].*$/, "", value)
                if (value ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/) {
                    n=split(value, octets, ".")
                    valid=(n==4)
                    for (j=1; j<=4; j++)
                        if (octets[j] < 0 || octets[j] > 255) valid=0
                    if (valid) print value
                }
            }
            if (field ~ /^(SRC|DST|src|dst|address)=/) {
                sub(/^[^=]*=/, "", field)
                if (field ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/) {
                    n=split(field, octets, ".")
                    valid=(n==4)
                    for (j=1; j<=4; j++)
                        if (octets[j] < 0 || octets[j] > 255) valid=0
                    if (valid) print field
                }
            }
        }
    }'
}

{
    echo "NETWORK LOG ANALYSIS REPORT"
    echo "Generated: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "System: $(hostname)"

    echo
    echo "=========================================="
    echo "1. LOG FILES SCANNED"
    echo "=========================================="
    printf '%s\n' "${LOG_FILES[@]}"

    echo
    echo "=========================================="
    echo "2. LATEST 10 NETWORK-RELATED EVENTS"
    echo "=========================================="
    if [[ -s "$TMP_NETWORK" ]]; then
        tail -n 10 "$TMP_NETWORK"
    else
        echo "No matching network-related events found."
    fi

    echo
    echo "=========================================="
    echo "3. IP ADDRESS FREQUENCY"
    echo "=========================================="
    if [[ -s "$TMP_NETWORK" ]]; then
        extract_ips < "$TMP_NETWORK" |
        sort | uniq -c | sort -nr |
        awk '{printf "%-18s %d occurrence(s)\n", $2, $1}'
    else
        echo "No network IP addresses found."
    fi

    echo
    echo "=========================================="
    echo "4. SUSPICIOUS NETWORK / SSH EVENTS"
    echo "=========================================="
    if [[ -s "$TMP_FAILED" ]]; then
        tail -n 10 "$TMP_FAILED"
    else
        echo "No matching failed SSH or firewall-block events found."
    fi

    echo
    echo "=========================================="
    echo "5. REPEATED FAILED ATTEMPTS BY IP"
    echo "=========================================="
    if [[ -s "$TMP_FAILED" ]]; then
        extract_ips < "$TMP_FAILED" |
        sort | uniq -c | sort -nr |
        awk '
            $1 >= 3 {
                printf "WARNING: %-18s %d matching events\n", $2, $1
                found=1
            }
            END {
                if (!found)
                    print "No IP with 3 or more matching events was found."
            }
        '
    else
        echo "No failed SSH or firewall-block events found."
    fi

    echo
    echo "=========================================="
    echo "6. ANALYSIS NOTES"
    echo "=========================================="
    echo "- Both plain-text and compressed log files are scanned."
    echo "- Network events and suspicious authentication events use separate filters."
    echo "- IP extraction uses source/destination fields, not arbitrary version numbers."
    echo "- Three or more matching events from one IP trigger a warning."
    echo "- Matching events are indicators, not proof of malicious activity."
    echo "- Results depend on available logs and enabled services."
} > "$REPORT"

echo "Log analysis completed."
echo "Report saved to: $REPORT"
echo
cat "$REPORT"
