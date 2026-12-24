#!/bin/bash
# PERINGATAN: skrip ini sengaja memicu kbuildsycoca6 --noincremental untuk mereproduksi lonjakan RAM plasmashell (+~560 MB). Jangan dipasang sebagai otomatis.
pid=$(pgrep -xo plasmashell)
rss() { awk '/^Rss:/{print int($2/1024)}' /proc/$pid/smaps_rollup; }
t() { # nama, perintah
  b=$(rss); eval "$2" >/dev/null 2>&1; sleep 25; a=$(rss)
  printf '%-34s sebelum=%4sMB sesudah=%4sMB  delta=%+dMB\n' "$1" "$b" "$a" $((a-b))
}
echo "pid $pid start $(date +%T)"
t "0 kontrol (tanpa aksi)"            "true"
t "1 gtk-update-icon-cache (user)"    'for d in $HOME/.local/share/icons/*/ /usr/share/icons/hicolor/; do [ -f "$d/index.theme" ] && gtk-update-icon-cache -q -f "$d"; done'
t "2 update-desktop-database"         'update-desktop-database $HOME/.local/share/applications'
t "3 kbuildsycoca6 --noincremental"   'kbuildsycoca6 --noincremental'
t "4 rm icon-cache.kcache"            'rm -f $HOME/.cache/icon-cache.kcache'
t "5 rm plasma_theme kcache"          'rm -f $HOME/.cache/plasma_theme_*.kcache'
t "6 kontrol akhir"                   "true"
echo "selesai $(date +%T)"
