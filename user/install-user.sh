#!/bin/sh
# Pasang bagian user (tanpa sudo): skrip + unit systemd --user.
set -e
D=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$HOME/.local/bin" "$HOME/.config/systemd/user"
install -m 755 "$D/post-apt-optimize" "$HOME/.local/bin/post-apt-optimize"
install -m 644 "$D/post-apt-optimize.path" "$D/post-apt-optimize.service" "$HOME/.config/systemd/user/"
systemctl --user daemon-reload
systemctl --user enable --now post-apt-optimize.path
echo "OK. Log: ~/.cache/post-apt-optimize.log"
