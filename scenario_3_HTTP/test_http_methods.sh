#!/usr/bin/env bash

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT="$SCRIPT_DIR/http_methods_report.txt"
TMP_BODY="$(mktemp)"
TMP_HEADERS="$(mktemp)"

trap 'rm -f "$TMP_BODY" "$TMP_HEADERS"' EXIT

API="https://jsonplaceholder.typicode.com"
LOCAL_SERVER="http://127.0.0.1:8080"

PASS=0
FAIL=0

echo "HTTP Methods Testing Report" > "$REPORT"
echo "Date: $(date)" >> "$REPORT"
echo "===================================" >> "$REPORT"

test_request() {
    METHOD="$1"
    URL="$2"
    EXPECTED="$3"
    DATA="${4:-}"

    echo
    echo "Testing $METHOD $URL"

    if [[ -n "$DATA" ]]; then
        STATUS=$(curl -sS \
            --connect-timeout 5 \
            --max-time 15 \
            -D "$TMP_HEADERS" -o "$TMP_BODY" \
            -w "%{http_code}" \
            -X "$METHOD" \
            -H "Content-Type: application/json" \
            -d "$DATA" \
            "$URL") || STATUS="000"
    else
        STATUS=$(curl -sS \
            --connect-timeout 5 \
            --max-time 15 \
            -D "$TMP_HEADERS" -o "$TMP_BODY" \
            -w "%{http_code}" \
            -X "$METHOD" \
            "$URL") || STATUS="000"
    fi

    if [[ "$STATUS" == "$EXPECTED" ]]; then
        echo "[PASS] Expected: $EXPECTED | Received: $STATUS"
        ((PASS+=1))
        RESULT="PASS"
    else
        echo "[FAIL] Expected: $EXPECTED | Received: $STATUS"
        ((FAIL+=1))
        RESULT="FAIL"
    fi

    {
        echo
        echo "Method: $METHOD"
        echo "URL: $URL"
        echo "Expected Status: $EXPECTED"
        echo "Actual Status: $STATUS"
        echo "Result: $RESULT"
        echo "Response Headers:"
        grep -vi "^set-cookie:" "$TMP_HEADERS" | tr -d "\r"
        echo "Response Body:"
        head -c 500 "$TMP_BODY"
        echo
        echo "-----------------------------------"
    } >> "$REPORT"
}

# 1. GET
test_request "GET" "$API/posts/1" "200"

# 2. POST
test_request "POST" "$API/posts" "201" \
'{"title":"DevOps Lab","body":"HTTP testing","userId":1}'

# 3. PUT
test_request "PUT" "$API/posts/1" "200" \
'{"id":1,"title":"Updated title","body":"Updated body","userId":1}'

# 4. DELETE
test_request "DELETE" "$API/posts/1" "200"

# 5. Not Found
test_request "GET" "$API/posts/999999" "404"

# 6. Internal Server Error
test_request "GET" "$LOCAL_SERVER/crash" "500"

echo
echo "==================================="
echo "Total Passed: $PASS"
echo "Total Failed: $FAIL"
echo "==================================="

{
    echo
    echo "==================================="
    echo "Total Passed: $PASS"
    echo "Total Failed: $FAIL"
} >> "$REPORT"

if [[ "$FAIL" -gt 0 ]]; then
    exit 1
fi

echo "Report saved to: $REPORT"
