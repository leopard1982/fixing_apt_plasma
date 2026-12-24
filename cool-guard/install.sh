#!/bin/sh
# Pasang cool-guard. Jalankan dengan sudo.
set -e
D=$(cd "$(dirname "$0")" && pwd)
install -m 755 -o root -g root "$D/cool-guard" /usr/local/sbin/cool-guard
install -m 644 -o root -g root "$D/cool-guard.service" /etc/systemd/system/cool-guard.service
systemctl daemon-reload && systemctl enable cool-guard.service && systemctl restart cool-guard.service
echo "OK. Status: systemctl status cool-guard | Log: journalctl -t cool-guard"
echo "Copot: sudo systemctl disable --now cool-guard; sudo rm /etc/systemd/system/cool-guard.service /usr/local/sbin/cool-guard"
