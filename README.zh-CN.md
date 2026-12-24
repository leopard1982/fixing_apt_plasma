[English](README.md) · [Bahasa Indonesia](README.id.md) · **简体中文** · [日本語](README.ja.md)

# fixing_apt_plasma

适用于 Debian 13 + KDE Plasma 6（X11）的脚本集合，让桌面在 `apt upgrade` 之后依然轻快、凉爽，
并附带用于排查 `plasmashell` 内存飙升的测量工具。

## 内容

| 目录 | 运行身份 | 作用 |
|---|---|---|
| `apt-hook/` | root（apt 钩子） | 每次 dpkg 事务结束后：把变更的软件包记录到 `/var/lib/post-apt-optimize/changed`，将 journal 裁剪到 300 MB，然后写入 `last` 作为触发信号。绝不会导致 apt 失败。 |
| `user/` | 用户（`systemd --user`） | `post-apt-optimize.path` 监视 `last`；45 秒后 `post-apt-optimize` 刷新图标/菜单缓存，并且**仅当** CPU ≥ 40% 或内存 ≥ 900 MB 时才重启 plasmashell。使用最低的 CPU/IO 优先级。 |
| `cool-guard/` | root（服务） | 设置 RAPL 功耗上限（PL1 12 W / PL2 18 W），当 CPU 温度 ≥ 68 °C 时逐级降低 `max_perf_pct`，≤ 58 °C 时再逐级恢复。上限为 85%（接电）/ 60%（电池）。 |
| `diagnostics/` | 用户 | 测量 plasmashell RSS 的脚本：空闲采样、逐步刷新测试、图标/sycoca 测试。 |

## 安装

```sh
sudo sh apt-hook/install.sh      # apt 钩子
sh user/install-user.sh          # 用户单元（无需 sudo）
sudo sh cool-guard/install.sh    # 可选：温度控制器
```

可选：`~/.config/post-apt-optimize.conf`（由用户脚本读取），用于在自定义锁屏被 `plasma-workspace` 升级覆盖时发出通知：

```sh
LOCKSCREEN_SRC="$HOME/path/to/custom-qml-folder"
LOCKSCREEN_FIX="sudo sh ~/path/to/reinstall-script.sh"
```

日志：`~/.cache/post-apt-optimize.log`，`journalctl -t cool-guard`。

## 卸载

```sh
sudo rm /etc/apt/apt.conf.d/99-post-upgrade-optimize /usr/local/sbin/post-upgrade-optimize
systemctl --user disable --now post-apt-optimize.path
sudo systemctl disable --now cool-guard && sudo rm /etc/systemd/system/cool-guard.service /usr/local/sbin/cool-guard
```

## 发现

- 在测试笔记本（i3-1115G4）上，即使 TLP 配置为 85%，`max_perf_pct` 仍为 100，RAPL PL1 为 200 W；
  `cool-guard` 会持续强制执行该限制。
- 空闲时 `plasmashell` 内存稳定（数分钟内约 358 MB），但在一连串缓存刷新之后，曾在几分钟内飙升到 900 MB 以上。
  增长发生在原生（C++）堆，而不是 JS 堆。单独运行 `update-desktop-database` 或单独运行 `gtk-update-icon-cache`
  **都没有**复现该飙升；确切原因仍在排查中（见 `diagnostics/`）。因此重启 plasmashell 是有条件的，而不是自动的。
- `PL1_W`、`PL2_W`、`HOT`、`COOL` 可通过环境变量或直接编辑 `cool-guard` 修改。
