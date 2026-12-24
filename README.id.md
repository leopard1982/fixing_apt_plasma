[English](README.md) · **Bahasa Indonesia** · [简体中文](README.zh-CN.md) · [日本語](README.ja.md)

# fixing_apt_plasma

Kumpulan skrip untuk Debian 13 + KDE Plasma 6 (X11) agar desktop tetap ringan dan dingin
setelah `apt upgrade`, plus alat ukur untuk menelusuri lonjakan memori `plasmashell`.

## Isi

| Folder | Jalan sebagai | Fungsi |
|---|---|---|
| `apt-hook/` | root (hook apt) | Setelah setiap transaksi dpkg: mencatat paket yang berubah ke `/var/lib/post-apt-optimize/changed`, memangkas journal ke 300 MB, lalu menulis `last` sebagai pemicu. Tidak pernah menggagalkan apt. |
| `user/` | user (`systemd --user`) | `post-apt-optimize.path` memantau `last`; 45 detik kemudian `post-apt-optimize` menyegarkan cache ikon/menu, dan **me-restart plasmashell hanya jika** CPU ≥ 40% atau RAM ≥ 900 MB. Prioritas CPU/IO terendah. |
| `cool-guard/` | root (service) | Memasang batas daya RAPL (PL1 12 W / PL2 18 W) dan menurunkan `max_perf_pct` bertahap saat suhu CPU ≥ 68 °C, menaikkannya lagi di ≤ 58 °C. Plafon 85% (AC) / 60% (baterai). |
| `diagnostics/` | user | Skrip pengukur RSS plasmashell: sampler idle, uji langkah refresh satu per satu, uji cache ikon/sycoca. |

## Pasang

```sh
sudo sh apt-hook/install.sh      # hook apt
sh user/install-user.sh          # unit user (tanpa sudo)
sudo sh cool-guard/install.sh    # opsional: pengendali suhu
```

Opsional, `~/.config/post-apt-optimize.conf` (dibaca skrip user) untuk memberi tahu jika lock screen kustom
tertimpa upgrade `plasma-workspace`:

```sh
LOCKSCREEN_SRC="$HOME/path/ke/folder-qml-kustom"
LOCKSCREEN_FIX="sudo sh ~/path/ke/skrip-pasang-ulang.sh"
```

Log: `~/.cache/post-apt-optimize.log`, `journalctl -t cool-guard`.

## Copot

```sh
sudo rm /etc/apt/apt.conf.d/99-post-upgrade-optimize /usr/local/sbin/post-upgrade-optimize
systemctl --user disable --now post-apt-optimize.path
sudo systemctl disable --now cool-guard && sudo rm /etc/systemd/system/cool-guard.service /usr/local/sbin/cool-guard
```

## Temuan

- Pada laptop uji (i3-1115G4), `max_perf_pct` tetap 100 dan RAPL PL1 bernilai 200 W meski TLP dikonfigurasi 85%;
  `cool-guard` menegakkan batas itu terus-menerus.
- Memori `plasmashell` idle stabil (~358 MB selama beberapa menit). **Penyebab lonjakan, terbukti dua kali:**
  menjalankan `kbuildsycoca6 --noincremental` membuat heap native (C++) plasmashell melonjak dari ~360 MB ke ~920 MB
  dalam 20 detik dan tidak pernah turun lagi. `update-desktop-database` sendirian dan `gtk-update-icon-cache` sendirian
  tidak melakukannya (+2 MB / +0 MB). Versi awal `post-apt-optimize` (dan helper klasik `plasma-refresh`) menjalankan
  perintah itu sendiri, jadi "perbaikan"-nya justru penyebab bengkaknya. Perintah itu sudah dibuang; KDE membangun ulang
  sycoca sendiri bila perlu. Restart bersyarat (CPU ≥ 40% atau RAM ≥ 900 MB) tetap ada sebagai jaring pengaman.
- `PL1_W`, `PL2_W`, `HOT`, dan `COOL` dapat diubah lewat variabel lingkungan atau dengan mengedit `cool-guard`.
