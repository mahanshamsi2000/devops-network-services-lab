#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT="$SCRIPT_DIR/http_headers_analysis.txt"
TMP_FILE="$(mktemp)"

trap 'rm -f "$TMP_FILE"' EXIT

SITES=(
    "https://github.com"
    "https://google.com"
    "https://stackoverflow.com"
)

echo "HTTP Headers Analysis Report" > "$REPORT"
echo "Date: $(date)" >> "$REPORT"
echo "========================================" >> "$REPORT"

for URL in "${SITES[@]}"; do
    echo
    echo "Analyzing: $URL"

    {
        echo
        echo "Website: $URL"
        echo "----------------------------------------"
    } >> "$REPORT"

    if curl -sS -L -I \
        --connect-timeout 10 \
        --max-time 30 \
        -w "\nFinal HTTP Status: %{http_code}\n" \
        "$URL" > "$TMP_FILE"; then

        cat "$TMP_FILE" >> "$REPORT"
        echo "[PASS] Headers received from $URL"
    else
        echo "[FAIL] Could not retrieve headers from $URL"
        {
            echo "Could not retrieve headers."
            cat "$TMP_FILE"
        } >> "$REPORT"
    fi

    {
        echo
        echo "Selected Headers:"
        grep -iE \
        '^(Content-Type|Server|Cache-Control|X-Frame-Options|Content-Security-Policy):' \
        "$TMP_FILE" || echo "No selected headers found."
        echo "========================================"
    } >> "$REPORT"
done

{
    echo
    echo "HEADER EXPLANATIONS"
    echo "========================================"
    echo
    echo "1. Content-Type:"
    echo "Specifies the media type of the response, such as text/html or application/json."
    echo
    echo "2. Server:"
    echo "Identifies the software or server handling the HTTP response."
    echo
    echo "3. Cache-Control:"
    echo "Defines caching policies, including whether and how long a response can be cached."
    echo
    echo "4. X-Frame-Options:"
    echo "Controls whether a page can be displayed inside a frame or iframe, helping prevent clickjacking."
    echo
    echo "5. Content-Security-Policy:"
    echo "Defines which sources are allowed for content such as scripts, styles, and images, helping reduce XSS risks."
} >> "$REPORT"

echo
echo "Analysis completed."
echo "Report saved to: $REPORT"
