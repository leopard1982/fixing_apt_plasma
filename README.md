**English** · [Bahasa Indonesia](README.id.md) · [简体中文](README.zh-CN.md) · [日本語](README.ja.md)

# fixing_apt_plasma

Scripts for Debian 13 + KDE Plasma 6 (X11) that keep the desktop light and cool after `apt upgrade`,
plus tools to measure `plasmashell` memory spikes.

## Contents

| Folder | Runs as | What it does |
|---|---|---|
| `apt-hook/` | root (apt hook) | After every dpkg transaction: records changed packages to `/var/lib/post-apt-optimize/changed`, trims the journal to 300 MB, then writes `last` as the trigger. Never makes apt fail. |
| `user/` | user (`systemd --user`) | `post-apt-optimize.path` watches `last`; 45 s later `post-apt-optimize` refreshes icon/menu caches and **restarts plasmashell only if** CPU ≥ 40% or RAM ≥ 900 MB. Lowest CPU/IO priority. |
| `cool-guard/` | root (service) | Applies a RAPL power cap (PL1 12 W / PL2 18 W) and lowers `max_perf_pct` step by step when CPU temperature ≥ 68 °C, raising it again at ≤ 58 °C. Ceiling 85% (AC) / 60% (battery). |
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
- Idle `plasmashell` memory is stable (~358 MB over several minutes). **Root cause of the spike, reproduced twice:**
  running `kbuildsycoca6 --noincremental` makes plasmashell's native (C++) heap jump from ~360 MB to ~920 MB within 20 s,
  and it never shrinks. `update-desktop-database` alone and `gtk-update-icon-cache` alone do not (+2 MB / +0 MB).
  The earlier versions of `post-apt-optimize` (and the classic `plasma-refresh` helper) ran that command themselves, so the
  "fix" caused the bloat. It has been removed; KDE rebuilds sycoca on its own when needed. The conditional restart
  (CPU ≥ 40% or RAM ≥ 900 MB) stays as a safety net.
- `PL1_W`, `PL2_W`, `HOT` and `COOL` can be changed through environment variables or by editing `cool-guard`.
