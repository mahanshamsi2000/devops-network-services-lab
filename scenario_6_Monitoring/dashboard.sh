#!/usr/bin/env bash
set -Eeuo pipefail

INTERVAL="${INTERVAL:-10}"
LOG_FILE="/var/log/syslog"

for cmd in ip ss awk date hostname; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "ERROR: Required command not found: $cmd" >&2
        exit 1
    }
done

sudo -v

show_dashboard() {
    clear

    echo "=============================================================="
    echo "                 NETWORK MONITORING DASHBOARD"
    echo "=============================================================="
    echo "Host: $(hostname)"
    echo "Time: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Refresh interval: ${INTERVAL} seconds"
    echo

    echo "---------------- NETWORK INTERFACES & IPs -------------------"
    ip -brief address show
    echo

    echo "---------------- ACTIVE TCP/UDP CONNECTIONS -----------------"
    printf "Active TCP/UDP sockets: "
    ss -H -ntu | wc -l
    echo
    ss -H -tun | head -n 8 || true
    echo

    echo "---------------- LISTENING PORTS ----------------------------"
    sudo ss -lntup
    echo

    echo "---------------- DNS CONFIGURATION --------------------------"
    if command -v resolvectl >/dev/null 2>&1; then
        resolvectl dns 2>/dev/null || true
    fi

    if [[ -r /etc/resolv.conf ]]; then
        awk '/^nameserver/ {print}' /etc/resolv.conf
    fi
    echo

    echo "---------------- LATEST 5 LOG ENTRIES -----------------------"
    if [[ -r "$LOG_FILE" ]]; then
        tail -n 5 "$LOG_FILE"
    else
        sudo tail -n 5 "$LOG_FILE"
    fi

    echo
    echo "=============================================================="
    echo "Press Ctrl+C to exit."
}

trap 'echo; echo "Dashboard stopped."; exit 0' INT TERM

while true; do
    show_dashboard
    sleep "$INTERVAL"
done
