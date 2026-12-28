#!/usr/bin/env bash
set -euo pipefail

FTP_USER="ftpuser"
FTP_HOME="/home/${FTP_USER}"
FTP_UPLOAD="${FTP_HOME}/upload"
CONFIG_SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/vsftpd.conf"
CONFIG_TARGET="/etc/vsftpd.conf"

# Actions: install (default) | install-anonymous | start | stop | restart | status
case "${1:-install}" in
    install) ;;
    install-anonymous) CONFIG_SOURCE="${CONFIG_SOURCE%.conf}_anonymous.conf" ;;
    start|stop|restart|status) systemctl --no-pager "$1" vsftpd; exit ;;
    *) echo "Usage: sudo bash $0 [install|install-anonymous|start|stop|restart|status]" >&2; exit 2 ;;
esac

if [[ "${EUID}" -ne 0 ]]; then
    echo "Please run this script with sudo:"
    echo "sudo bash $0"
    exit 1
fi

if ! command -v apt-get >/dev/null 2>&1; then
    echo "This script requires an apt-based Linux distribution."
    exit 1
fi

if [[ ! -f "${CONFIG_SOURCE}" ]]; then
    echo "Configuration file not found: ${CONFIG_SOURCE}"
    exit 1
fi

echo "[1/6] Installing vsftpd..."
command -v vsftpd >/dev/null || apt-get update
command -v vsftpd >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get install -y vsftpd

echo "[2/6] Creating dedicated FTP user if needed..."
if ! id "${FTP_USER}" >/dev/null 2>&1; then
    adduser "${FTP_USER}"
else
    echo "User ${FTP_USER} already exists."
fi

echo "[3/6] Preparing FTP directories..."
mkdir -p "${FTP_UPLOAD}"
chown root:root "${FTP_HOME}"
chmod 755 "${FTP_HOME}"
chown "${FTP_USER}:${FTP_USER}" "${FTP_UPLOAD}"
chmod 755 "${FTP_UPLOAD}"

echo "[4/6] Backing up and installing configuration..."
if [[ -f "${CONFIG_TARGET}" ]]; then
    cp -a "${CONFIG_TARGET}" "${CONFIG_TARGET}.backup.$(date +%Y%m%d%H%M%S)"
fi
install -m 644 "${CONFIG_SOURCE}" "${CONFIG_TARGET}"

echo "[5/6] Enabling and restarting FTP service..."
systemctl enable vsftpd
systemctl restart vsftpd

echo "[6/6] Checking service status..."
systemctl --no-pager --full status vsftpd

echo
echo "FTP setup completed."
echo "Server binding: 127.0.0.1:21"
echo "FTP user: ${FTP_USER}"
echo "Upload directory: ${FTP_UPLOAD}"
echo "Anonymous access: $(grep -m1 "^anonymous_enable=" "$CONFIG_TARGET" | cut -d= -f2)"
echo "Note: FTP is unencrypted. Use SFTP or SCP outside this local lab."
