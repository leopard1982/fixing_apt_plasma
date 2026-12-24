[English](README.md) · **Bahasa Indonesia** · [简体中文](README.zh-CN.md) · [日本語](README.ja.md)

# fixing_apt_plasma

Kumpulan skrip untuk Debian 13 + KDE Plasma 6 (X11) agar desktop tetap ringan dan dingin
setelah `apt upgrade`, plus alat ukur untuk menelusuri lonjakan memori `plasmashell`.

## Isi

| Folder | Jalan sebagai | Fungsi |
|---|---|---|
| `apt-hook/` | root (hook apt) | Setelah setiap transaksi dpkg: mencatat paket yang berubah ke `/var/lib/post-apt-optimize/changed`, memangkas journal ke 300 MB, lalu menulis `last` sebagai pemicu. Tidak pernah menggagalkan apt. |
| `user/` | user (`systemd --user`) | `post-apt-optimize.path` memantau `last`; 45 detik kemudian `post-apt-optimize` memantau plasmashell selama 5 menit (KDE membangun ulang sycoca di waktu yang tak pasti setelah dpkg) dan **me-restart-nya sekali** bila RAM naik ≥ 250 MB atau mencapai 900 MB, atau CPU ≥ 40% pada dua pengecekan berturut-turut. Prioritas CPU/IO terendah. |
| `cool-guard/` | root (service) | Memasang batas daya RAPL (PL1 12 W / PL2 18 W) dan menurunkan `max_perf_pct` bertahap saat suhu CPU ≥ 68 °C, menaikkannya lagi di ≤ 58 °C. Plafon 70% (AC) / 60% (baterai). |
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
- Memori `plasmashell` idle stabil (~358 MB selama beberapa menit). **Penyebab lonjakan, terbukti berulang:**
  perubahan sycoca apa pun membuat heap native (C++) plasmashell melonjak dari ~360 MB ke ~920 MB dalam 20 detik dan tidak
  pernah turun: `kbuildsycoca6 --noincremental` → 919 MB, `kbuildsycoca6` inkremental biasa → 917 MB. `update-desktop-database`,
  `gtk-update-icon-cache`, dan menghapus file kcache tidak melakukannya sendirian (+2 / +0 / +0 MB).
  Penyetelan alokator (`MALLOC_ARENA_MAX`, `MALLOC_MMAP_THRESHOLD_`, `MALLOC_TRIM_THRESHOLD_`) **tidak** membantu (912 MB), jadi
  bukan fragmentasi heap; satu-satunya obat yang ditemukan adalah me-restart plasmashell.
- Versi awal `post-apt-optimize` (dan helper klasik `plasma-refresh`) menyegarkan cache dan menjalankan `kbuildsycoca6` sendiri,
  jadi "perbaikan"-nya justru penyebab bengkaknya (358 → 916 MB dalam 10 detik). Seluruh blok itu dibuang; trigger dpkg sudah
  memperbarui cache sistem. Skrip sekarang hanya memantau dan me-restart sekali bila plasmashell membengkak.
- `kdialog --passivepopup` bisa menahan tanpa batas; skrip menjalankannya di latar belakang dengan `timeout`.
- Uji panas (4 thread beban penuh, 120 detik, AC): suhu CPU naik dari 45 °C ke dataran ±61 °C (puncak 62 °C) pada ±3,0 GHz stabil,
  tanpa throttling, dan turun lagi ke 42 °C dalam ±30 detik. `cool-guard` tidak perlu bertindak (ambang 68 °C). Dengan turbo mati,
  `max_perf_pct` baru membatasi CPU di bawah ±70% (`turbo_pct` = 30), sehingga plafon di AC adalah 70%, bukan 85%; pada 85% frekuensi tetap 3,0 GHz.
- `PL1_W`, `PL2_W`, `HOT`, dan `COOL` dapat diubah lewat variabel lingkungan atau dengan mengedit `cool-guard`.

## Profil baterai dan target daya

- Di baterai `cool-guard` memakai PL1 12 W / PL2 18 W dan plafon 60% (AC: 70%). Target daya berumpan balik opsional (`BAT_W_MAX`, mati bawaan) menurunkan frekuensi CPU untuk menahan daya total, dan melepas diri bila CPU terbukti bukan penyebab.
- Catatan terukur: dengan banyak aplikasi terbuka, menekan CPU ke lantai hanya menghemat ~0,5 W; periksa dulu batas frekuensi lain di sistem Anda (aturan lama mengunci 800 MHz saat baterai <=50% dan justru menambah daya).
