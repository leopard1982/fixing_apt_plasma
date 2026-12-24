#!/bin/bash
pid=$(pgrep -xo plasmashell)
echo "pid $pid"
for i in $(seq 1 "${1:-16}"); do
  r=$(awk '/^(Rss|Pss_Anon|Pss_File)/{a[$1]+=$2} END{printf "rss=%dMB anon=%dMB file=%dMB", a["Rss:"]/1024, a["Pss_Anon:"]/1024, a["Pss_File:"]/1024}' /proc/$pid/smaps_rollup 2>/dev/null)
  c=$(ps -o pcpu= -p $pid)
  echo "$(date +%T) $r cpu=$c"
  sleep 15
done
