**English** · [Bahasa Indonesia](README.id.md) · [简体中文](README.zh-CN.md) · [日本語](README.ja.md)

# fixing_apt_plasma

Scripts for Debian 13 + KDE Plasma 6 (X11) that keep the desktop light and cool after `apt upgrade`,
plus tools to measure `plasmashell` memory spikes.

## Contents

| Folder | Runs as | What it does |
|---|---|---|
| `apt-hook/` | root (apt hook) | After every dpkg transaction: records changed packages to `/var/lib/post-apt-optimize/changed`, trims the journal to 300 MB, then writes `last` as the trigger. Never makes apt fail. |
| `user/` | user (`systemd --user`) | `post-apt-optimize.path` watches `last`; 45 s later `post-apt-optimize` watches plasmashell for 5 minutes (KDE rebuilds sycoca at an unpredictable moment after dpkg) and **restarts it once** if RAM grows ≥ 250 MB or reaches 900 MB, or CPU stays ≥ 40% for two checks. Lowest CPU/IO priority. |
| `cool-guard/` | root (service) | Applies a RAPL power cap (PL1 12 W / PL2 18 W) and lowers `max_perf_pct` step by step when CPU temperature ≥ 68 °C, raising it again at ≤ 58 °C. Ceiling 70% (AC) / 60% (battery). |
| `diagnostics/` | user | Scripts that measure plasmashell RSS: idle sampler, step-by-step refresh test, icon/sycoca test. |

## Install

```sh
sudo sh apt-hook/install.sh      # apt hook
sh user/install-user.sh          # user units (no sudo)
sudo sh cool-guard/install.sh    # optional: temperature controller
```

Optional `~/.config/post-apt-optimize.conf` (read by the user script) to be notified when a custom lock screen
is overwritten by a `plasma-workspace` upgrade:

```sh
LOCKSCREEN_SRC="$HOME/path/to/custom-qml-folder"
LOCKSCREEN_FIX="sudo sh ~/path/to/reinstall-script.sh"
```

Logs: `~/.cache/post-apt-optimize.log`, `journalctl -t cool-guard`.

## Uninstall

```sh
sudo rm /etc/apt/apt.conf.d/99-post-upgrade-optimize /usr/local/sbin/post-upgrade-optimize
systemctl --user disable --now post-apt-optimize.path
sudo systemctl disable --now cool-guard && sudo rm /etc/systemd/system/cool-guard.service /usr/local/sbin/cool-guard
```

## Findings

- On the test laptop (i3-1115G4), `max_perf_pct` stayed at 100 and RAPL PL1 was 200 W even though TLP was configured for 85%;
  `cool-guard` enforces that limit continuously.
- Idle `plasmashell` memory is stable (~358 MB over several minutes). **Root cause of the spike, reproduced repeatedly:**
  any sycoca change makes plasmashell's native (C++) heap jump from ~360 MB to ~920 MB within 20 s and it never shrinks:
  `kbuildsycoca6 --noincremental` → 919 MB, plain incremental `kbuildsycoca6` → 917 MB. `update-desktop-database`,
  `gtk-update-icon-cache` and deleting the kcache files do not do it on their own (+2 / +0 / +0 MB).
  Allocator tuning (`MALLOC_ARENA_MAX`, `MALLOC_MMAP_THRESHOLD_`, `MALLOC_TRIM_THRESHOLD_`) does **not** help (912 MB), so it is not
  heap fragmentation; the only cure found is restarting plasmashell.
- Earlier versions of `post-apt-optimize` (and the classic `plasma-refresh` helper) refreshed caches and ran `kbuildsycoca6`
  themselves, so the "fix" caused the bloat (358 → 916 MB in 10 s). That whole block was removed; dpkg triggers already refresh
  system caches. The script now only watches and restarts once when plasmashell has bloated.
- `kdialog --passivepopup` can block indefinitely; the script runs it in the background under `timeout`.
- Heat test (4 threads at full load, 120 s, AC): CPU temperature rose from 45 °C to a plateau of ~61 °C (peak 62 °C) at a steady ~3.0 GHz,
  with no throttling, and fell back to 42 °C within ~30 s. `cool-guard` never had to act (threshold 68 °C). With turbo disabled,
  `max_perf_pct` only limits the CPU below ~70% (`turbo_pct` = 30), so the ceiling on AC is 70%, not 85%; at 85% the frequency stayed at 3.0 GHz.
- `PL1_W`, `PL2_W`, `HOT` and `COOL` can be changed through environment variables or by editing `cool-guard`.

## Battery profile and power target

- On battery `cool-guard` uses PL1 12 W / PL2 18 W and a 60% ceiling (AC: 70%). An optional closed-loop power target (`BAT_W_MAX`, off by default) lowers CPU frequency to hold total draw, and releases itself if the CPU is proven not to be the cause.
- Measured caveat: with many apps open, capping the CPU to its floor saved only ~0.5 W; check any other frequency limit on your system first (a pre-existing rule pinned 800 MHz at <=50% battery and made power worse).
