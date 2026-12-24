#!/bin/bash
# PERINGATAN: skrip ini sengaja memicu kbuildsycoca6 --noincremental untuk mereproduksi lonjakan RAM plasmashell (+~560 MB). Jangan dipasang sebagai otomatis.
rss() { awk '/^Rss:/{print int($2/1024)}' /proc/$(pgrep -xo plasmashell)/smaps_rollup; }
icons() { for d in $HOME/.local/share/icons/*/; do [ -f "$d/index.theme" ] && gtk-update-icon-cache -q -f "$d"; done; }
trial() { # label, cmd
  systemctl --user restart plasma-plasmashell.service; sleep 50
  r0=$(rss); eval "$2" >/dev/null 2>&1
  out=""; for i in 1 2 3 4; do sleep 20; out="$out $(rss)"; done
  printf '%-38s segar=%4sMB; tiap 20s:%s MB\n' "$1" $r0 "$out"
}
echo "mulai $(date +%T)"
trial "C gtk-update-icon-cache (user)" icons
trial "D kbuildsycoca6 --noincremental" "kbuildsycoca6 --noincremental"
echo "selesai $(date +%T)"
