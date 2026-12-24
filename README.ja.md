[English](README.md) · [Bahasa Indonesia](README.id.md) · [简体中文](README.zh-CN.md) · **日本語**

# fixing_apt_plasma

Debian 13 + KDE Plasma 6（X11）向けのスクリプト集です。`apt upgrade` の後もデスクトップを軽く、涼しく保ち、
`plasmashell` のメモリ急増を調べるための計測ツールも含みます。

## 内容

| フォルダ | 実行ユーザー | 役割 |
|---|---|---|
| `apt-hook/` | root（apt フック） | dpkg のトランザクションごとに、変更されたパッケージを `/var/lib/post-apt-optimize/changed` に記録し、journal を 300 MB に縮小して、トリガーとして `last` を書き込みます。apt を失敗させることはありません。 |
| `user/` | ユーザー（`systemd --user`） | `post-apt-optimize.path` が `last` を監視し、45 秒後に `post-apt-optimize` が plasmashell を 5 分間監視します（dpkg の後、KDE は不定のタイミングで sycoca を再構築します）。RAM が 250 MB 以上増えるか 900 MB に達する、または CPU が 2 回連続で 40% 以上の場合に、**1 回だけ再起動**します。CPU/IO の優先度は最低です。 |
| `cool-guard/` | root（サービス） | RAPL の電力上限（PL1 12 W / PL2 18 W）を設定し、CPU 温度が 68 °C 以上で `max_perf_pct` を段階的に下げ、58 °C 以下で再び上げます。上限は 70%（AC）/ 60%（バッテリー）。 |
| `diagnostics/` | ユーザー | plasmashell の RSS を計測するスクリプト：アイドル時サンプラー、更新手順の個別テスト、アイコン/sycoca テスト。 |

## インストール

```sh
sudo sh apt-hook/install.sh      # apt フック
sh user/install-user.sh          # ユーザーユニット（sudo 不要）
sudo sh cool-guard/install.sh    # 任意：温度コントローラ
```

任意：`~/.config/post-apt-optimize.conf`（ユーザースクリプトが読み込みます）で、カスタムロック画面が
`plasma-workspace` のアップグレードで上書きされたときに通知を受け取れます。

```sh
LOCKSCREEN_SRC="$HOME/path/to/custom-qml-folder"
LOCKSCREEN_FIX="sudo sh ~/path/to/reinstall-script.sh"
```

ログ：`~/.cache/post-apt-optimize.log`、`journalctl -t cool-guard`。

## アンインストール

```sh
sudo rm /etc/apt/apt.conf.d/99-post-upgrade-optimize /usr/local/sbin/post-upgrade-optimize
systemctl --user disable --now post-apt-optimize.path
sudo systemctl disable --now cool-guard && sudo rm /etc/systemd/system/cool-guard.service /usr/local/sbin/cool-guard
```

## 調査結果

- テスト機（i3-1115G4）では、TLP を 85% に設定していても `max_perf_pct` は 100 のまま、RAPL PL1 は 200 W でした。
  `cool-guard` はこの上限を継続的に適用します。
- アイドル時の `plasmashell` のメモリは安定（数分間で約 358 MB）しています。**急増の原因（繰り返し再現）：**
  sycoca が変化すると、plasmashell のネイティブ（C++）ヒープが 20 秒で約 360 MB から約 920 MB に跳ね上がり、縮みません：
  `kbuildsycoca6 --noincremental` → 919 MB、通常の増分 `kbuildsycoca6` → 917 MB。`update-desktop-database` 単独、
  `gtk-update-icon-cache` 単独、kcache ファイルの削除単独では起きません（それぞれ +2 / +0 / +0 MB）。
  アロケータ調整（`MALLOC_ARENA_MAX`、`MALLOC_MMAP_THRESHOLD_`、`MALLOC_TRIM_THRESHOLD_`）は**効果なし**（912 MB）で、
  ヒープの断片化ではありません。見つかった唯一の対処は plasmashell の再起動です。
- 以前の `post-apt-optimize`（および従来の `plasma-refresh`）はキャッシュ更新と `kbuildsycoca6` を自分で実行していたため、
  「修正」自体が肥大化の原因でした（10 秒で 358 → 916 MB）。そのブロック全体を削除しました。システムのキャッシュは
  dpkg のトリガーが更新します。スクリプトは今は監視し、plasmashell が肥大化したときに 1 回だけ再起動します。
- `kdialog --passivepopup` は無期限にブロックすることがあるため、バックグラウンドかつ `timeout` 付きで実行します。
- 発熱テスト（4 スレッド全負荷、120 秒、AC）：CPU 温度は 45 °C から約 61 °C で頭打ち（最高 62 °C）になり、約 3.0 GHz で安定、
  スロットリングはなく、約 30 秒で 42 °C に戻りました。`cool-guard` が動く必要はありませんでした（しきい値 68 °C）。ターボ無効時は
  `max_perf_pct` が約 70% 未満でしか CPU を制限しない（`turbo_pct` = 30）ため、AC の上限は 85% ではなく 70% です。85% では周波数は 3.0 GHz のままでした。
- `PL1_W`、`PL2_W`、`HOT`、`COOL` は環境変数、または `cool-guard` を編集して変更できます。

## バッテリープロファイルと電力目標

- バッテリー時の `cool-guard` は PL1 12 W / PL2 18 W、上限 60%（AC は 70%）。任意の閉ループ電力目標（`BAT_W_MAX`、既定はオフ）は CPU 周波数を下げて総消費電力を抑え、CPU が原因でないと判明すれば自動で解除します。
- 実測の注意：多数のアプリを開いた状態では CPU を下限まで絞っても約 0.5 W しか下がりませんでした。まず他の周波数制限を確認してください（既存ルールが電池 <=50% で 800 MHz に固定し、かえって消費電力が増えていました）。
