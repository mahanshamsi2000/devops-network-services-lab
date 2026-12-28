#!/usr/bin/env bash
#==============================================================================
# ftp_operations.sh - FTP client operations with curl: connect, list, download,
#                     upload and verify.
#
# Usage:
#   ./ftp_operations.sh [local_source] [local_download]
#       Local lab server (vsftpd from setup_ftp.sh): list, upload, download, compare.
#   ./ftp_operations.sh --public [host]
#       Anonymous access to a public FTP server (default: ftp.gnu.org):
#       list the root directory and download one small file.
#   ./ftp_operations.sh --help
#
# Environment (local mode): FTP_HOST=127.0.0.1  FTP_USER=ftpuser  REMOTE_DIR=upload
#
# The password is asked once (hidden) and handed to curl through a temporary
# netrc file (mode 600, deleted on exit). It never appears on the command line
# (visible in "ps") or in the shell history. The netrc format does not support
# passwords that contain spaces.
# Needs: bash, curl, cmp, awk
#==============================================================================
set -euo pipefail

FTP_HOST="${FTP_HOST:-127.0.0.1}"
FTP_USER="${FTP_USER:-ftpuser}"
REMOTE_DIR="${REMOTE_DIR:-upload}"
REMOTE_FILE="ftp_upload_test.txt"
NETRC=""

trap 'rm -f "${NETRC:-}"' EXIT

usage() {
    cat << 'TXT'
Usage:
  ftp_operations.sh [local_source] [local_download]   local vsftpd lab server
  ftp_operations.sh --public [host]                    public server, anonymous
  ftp_operations.sh --help
Environment: FTP_HOST, FTP_USER, REMOTE_DIR (local mode)
TXT
}

prompt_password() {
    local pw
    read -r -s -p "Password for ${FTP_USER}@${FTP_HOST}: " pw
    echo
    NETRC="$(mktemp)"
    chmod 600 "${NETRC}"
    printf 'machine %s login %s password %s\n' "${FTP_HOST}" "${FTP_USER}" "${pw}" > "${NETRC}"
}

public_demo() {
    local host="${1:-ftp.gnu.org}" listing file out
    echo "Public FTP server: ${host} (anonymous access, no password needed)"
    echo
    echo "[1/3] Listing the root directory (first 10 entries)..."
    if ! listing="$(curl --silent --show-error --fail --max-time 20 "ftp://${host}/")"; then
        echo "ERROR: cannot list ftp://${host}/ (server down, or FTP blocked on this network)." >&2
        return 1
    fi
    printf '%s\n' "${listing}" | sed -n '1,10p'

    echo
    echo "[2/3] Looking for a small regular file (< 100 KB)..."
    file="$(printf '%s\n' "${listing}" | awk '$1 ~ /^-/ && $5 < 100000 {print $9; exit}')"
    if [[ -z "${file}" ]]; then
        echo "No small file in the root directory of ${host}; try another host."
        return 0
    fi
    echo "Chosen file: ${file}"

    echo
    echo "[3/3] Downloading it..."
    out="$(mktemp)"
    curl --silent --show-error --fail --max-time 30 -o "${out}" "ftp://${host}/${file}"
    echo "Downloaded $(wc -c < "${out}") bytes. First line:"
    head -n 1 "${out}" | tr -cd '[:print:]' | cut -c1-100
    echo
    rm -f "${out}"
}

local_demo() {
    local source="${1:-/tmp/ftp_upload_test.txt}" download="${2:-/tmp/ftp_download_test.txt}"
    local url="ftp://${FTP_HOST}/${REMOTE_DIR}"

    if [[ ! -f "${source}" ]]; then
        echo "Creating test file: ${source}"
        mkdir -p "$(dirname "${source}")"
        echo "FTP upload and download test - DevOps Network Lab" > "${source}"
    fi

    echo "FTP server: ${FTP_HOST}   user: ${FTP_USER}   remote directory: ${REMOTE_DIR}"
    prompt_password
    fetch() { curl --silent --show-error --fail --max-time 30 --netrc-file "${NETRC}" "$@"; }

    echo
    echo "[1/4] Listing remote files..."
    fetch "${url}/"

    echo
    echo "[2/4] Uploading file..."
    fetch --upload-file "${source}" "${url}/${REMOTE_FILE}"
    echo "Uploaded ${source} as ${REMOTE_FILE}"

    echo
    echo "[3/4] Downloading file..."
    fetch "${url}/${REMOTE_FILE}" --output "${download}"
    echo "Saved to ${download}"

    echo
    echo "[4/4] Comparing source and downloaded files..."
    if cmp -s "${source}" "${download}"; then
        echo "PASS: Upload and download verified."
    else
        echo "FAIL: Downloaded file differs from source." >&2
        return 1
    fi
}

command -v curl > /dev/null 2>&1 || { echo "Error: curl is not installed." >&2; exit 1; }

case "${1:-}" in
    -h|--help) usage ;;
    --public)  public_demo "${2:-ftp.gnu.org}" ;;
    -*)        echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
    *)         local_demo "${1:-}" "${2:-}" ;;
esac
