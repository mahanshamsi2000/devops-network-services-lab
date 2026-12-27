#!/usr/bin/env bash
set -euo pipefail

FTP_HOST="${FTP_HOST:-127.0.0.1}"
FTP_USER="${FTP_USER:-ftpuser}"
REMOTE_DIR="${REMOTE_DIR:-upload}"
LOCAL_SOURCE="${1:-/tmp/ftp_upload_test.txt}"
LOCAL_DOWNLOAD="${2:-/tmp/ftp_download_test.txt}"
REMOTE_FILE="ftp_upload_test.txt"

if ! command -v curl >/dev/null 2>&1; then
    echo "Error: curl is not installed."
    exit 1
fi

if [[ ! -f "${LOCAL_SOURCE}" ]]; then
    echo "Creating test file: ${LOCAL_SOURCE}"
    mkdir -p "$(dirname "${LOCAL_SOURCE}")"
    echo "FTP upload and download test - DevOps Network Lab" > "${LOCAL_SOURCE}"
fi

echo "FTP server: ${FTP_HOST}"
echo "FTP user: ${FTP_USER}"
echo "Remote directory: ${REMOTE_DIR}"

echo
echo "[1/4] Listing remote files..."
curl --fail --show-error --user "${FTP_USER}" \
    "ftp://${FTP_HOST}/${REMOTE_DIR}/"

echo
echo "[2/4] Uploading file..."
curl --fail --show-error --user "${FTP_USER}" \
    --upload-file "${LOCAL_SOURCE}" \
    "ftp://${FTP_HOST}/${REMOTE_DIR}/${REMOTE_FILE}"

echo
echo "[3/4] Downloading file..."
curl --fail --show-error --user "${FTP_USER}" \
    "ftp://${FTP_HOST}/${REMOTE_DIR}/${REMOTE_FILE}" \
    --output "${LOCAL_DOWNLOAD}"

echo
echo "[4/4] Comparing source and downloaded files..."
if cmp -s "${LOCAL_SOURCE}" "${LOCAL_DOWNLOAD}"; then
    echo "PASS: Upload and download verified."
else
    echo "FAIL: Downloaded file differs from source."
    exit 1
fi

echo
echo "FTP operations completed successfully."
