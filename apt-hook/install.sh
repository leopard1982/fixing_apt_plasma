#!/bin/sh
# Pasang hook apt pasca-upgrade. Jalankan dengan sudo.
set -e
D=$(cd "$(dirname "$0")" && pwd)
install -m 755 -o root -g root "$D/post-upgrade-optimize" /usr/local/sbin/post-upgrade-optimize
install -m 644 -o root -g root "$D/99-post-upgrade-optimize" /etc/apt/apt.conf.d/99-post-upgrade-optimize
mkdir -p /var/lib/post-apt-optimize && chmod 755 /var/lib/post-apt-optimize
echo "OK terpasang."
echo "Copot: sudo rm /etc/apt/apt.conf.d/99-post-upgrade-optimize /usr/local/sbin/post-upgrade-optimize"
