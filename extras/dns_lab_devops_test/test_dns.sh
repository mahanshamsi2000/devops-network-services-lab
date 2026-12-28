#!/usr/bin/env bash
set -euo pipefail

DNS_SERVER="127.0.0.1"
ZONE="devops.test"
PASSED=0
FAILED=0

check_record() {
    local description="$1"
    local query="$2"
    local type="$3"
    local expected="$4"
    local actual

    actual=$(dig @"${DNS_SERVER}" "${query}" "${type}" +short)

    if [[ "${actual}" == "${expected}" ]]; then
        echo "[PASS] ${description}"
        ((PASSED+=1))
    else
        echo "[FAIL] ${description}"
        echo "       Expected: ${expected}"
        echo "       Actual:   ${actual:-<empty>}"
        ((FAILED+=1))
    fi
}

echo "DNS Server: ${DNS_SERVER}"
echo "DNS Zone: ${ZONE}"
echo

check_record "Root A record" \
    "${ZONE}" A "192.0.2.10"

check_record "WWW A record" \
    "www.${ZONE}" A "192.0.2.10"

check_record "API A record" \
    "api.${ZONE}" A "192.0.2.20"

check_record "Mail A record" \
    "mail.${ZONE}" A "192.0.2.30"

check_record "MX record" \
    "${ZONE}" MX "10 mail.${ZONE}."

check_record "CNAME record" \
    "ftp.${ZONE}" CNAME "www.${ZONE}."

echo

if dig @"${DNS_SERVER}" google.com A +noall +comments |
    grep -q 'status: REFUSED'; then
    echo "[PASS] Recursive DNS is disabled"
    ((PASSED+=1))
else
    echo "[FAIL] Recursive DNS should be disabled"
    ((FAILED+=1))
fi

echo
echo "=============================="
echo "DNS Test Summary"
echo "Passed: ${PASSED}"
echo "Failed: ${FAILED}"
echo "=============================="

if [[ "${FAILED}" -gt 0 ]]; then
    exit 1
fi
