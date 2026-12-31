#!/bin/sh
# Remove ALS installed by install.sh.
#
#   sudo ./uninstall.sh [--purge]
#
#   --purge   also delete /etc/als (your settings), /var/lib/als and the als user
#
# Diagnostic tools installed with --with-tools are left in place.
set -eu

PURGE=0
for arg in "$@"; do
    case "$arg" in
        --purge) PURGE=1 ;;
        -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    echo "Please run as root, e.g. sudo $0 $*" >&2
    exit 1
fi

if command -v systemctl >/dev/null 2>&1 && [ -f /etc/systemd/system/als.service ]; then
    echo "==> Stopping and removing the systemd service"
    systemctl disable --now als >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/als.service
    systemctl daemon-reload
fi

echo "==> Removing /usr/local/bin/als"
rm -f /usr/local/bin/als

if [ "$PURGE" -eq 1 ]; then
    echo "==> Removing /etc/als, /var/lib/als and the als user"
    rm -rf /etc/als /var/lib/als
    if id als >/dev/null 2>&1; then
        if command -v userdel >/dev/null 2>&1; then userdel als; else deluser als; fi
    fi
else
    echo "Kept /etc/als/als.env (use --purge to delete it)."
fi
