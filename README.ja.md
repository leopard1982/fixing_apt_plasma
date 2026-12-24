[English](README.md) · [Bahasa Indonesia](README.id.md) · [简体中文](README.zh-CN.md) · **日本語**

# fixing_apt_plasma

Debian 13 + KDE Plasma 6（X11）向けのスクリプト集です。`apt upgrade` の後もデスクトップを軽く、涼しく保ち、
`plasmashell` のメモリ急増を調べるための計測ツールも含みます。

## 内容

| フォルダ | 実行ユーザー | 役割 |
|---|---|---|
| `apt-hook/` | root（apt フック） | dpkg のトランザクションごとに、変更されたパッケージを `/var/lib/post-apt-optimize/changed` に記録し、journal を 300 MB に縮小して、トリガーとして `last` を書き込みます。apt を失敗させることはありません。 |
| `user/` | ユーザー（`systemd --user`） | `post-apt-optimize.path` が `last` を監視し、45 秒後に `post-apt-optimize` がアイコン/メニューのキャッシュを更新します。CPU ≥ 40% または RAM ≥ 900 MB の場合**のみ** plasmashell を再起動します。CPU/IO の優先度は最低です。 |
| `cool-guard/` | root（サービス） | RAPL の電力上限（PL1 12 W / PL2 18 W）を設定し、CPU 温度が 68 °C 以上で `max_perf_pct` を段階的に下げ、58 °C 以下で再び上げます。上限は 85%（AC）/ 60%（バッテリー）。 |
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
- アイドル時の `plasmashell` のメモリは安定（数分間で約 358 MB）しています。**急増の原因（2 回再現）：**
  `kbuildsycoca6 --noincremental` を実行すると、plasmashell のネイティブ（C++）ヒープが 20 秒で約 360 MB から約 920 MB に
  跳ね上がり、その後も縮みません。`update-desktop-database` 単独や `gtk-update-icon-cache` 単独では起きません
  （それぞれ +2 MB / +0 MB）。以前の `post-apt-optimize`（および従来の `plasma-refresh`）はこのコマンドを自分で実行していたため、
  「修正」自体が肥大化の原因でした。このコマンドは削除しました。sycoca は必要なときに KDE が自動で再構築します。
  条件付き再起動（CPU ≥ 40% または RAM ≥ 900 MB）は安全網として残しています。
- `PL1_W`、`PL2_W`、`HOT`、`COOL` は環境変数、または `cool-guard` を編集して変更できます。
