[English](README.md) · [Bahasa Indonesia](README.id.md) · **简体中文** · [日本語](README.ja.md)

# fixing_apt_plasma

适用于 Debian 13 + KDE Plasma 6（X11）的脚本集合，让桌面在 `apt upgrade` 之后依然轻快、凉爽，
并附带用于排查 `plasmashell` 内存飙升的测量工具。

## 内容

| 目录 | 运行身份 | 作用 |
|---|---|---|
| `apt-hook/` | root（apt 钩子） | 每次 dpkg 事务结束后：把变更的软件包记录到 `/var/lib/post-apt-optimize/changed`，将 journal 裁剪到 300 MB，然后写入 `last` 作为触发信号。绝不会导致 apt 失败。 |
| `user/` | 用户（`systemd --user`） | `post-apt-optimize.path` 监视 `last`；45 秒后 `post-apt-optimize` 对 plasmashell 监视 5 分钟（dpkg 之后 KDE 会在不确定的时刻重建 sycoca），当内存增长 ≥ 250 MB 或达到 900 MB，或 CPU 连续两次检查 ≥ 40% 时，**仅重启一次**。使用最低的 CPU/IO 优先级。 |
| `cool-guard/` | root（服务） | 设置 RAPL 功耗上限（PL1 12 W / PL2 18 W），当 CPU 温度 ≥ 68 °C 时逐级降低 `max_perf_pct`，≤ 58 °C 时再逐级恢复。上限为 70%（接电）/ 60%（电池）。 |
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
- 空闲时 `plasmashell` 内存稳定（数分钟内约 358 MB）。**飙升的根本原因（多次复现）：**
  任何 sycoca 变化都会使 plasmashell 的原生（C++）堆在 20 秒内从约 360 MB 跳到约 920 MB，且不会回落：
  `kbuildsycoca6 --noincremental` → 919 MB，普通增量 `kbuildsycoca6` → 917 MB。单独运行 `update-desktop-database`、
  `gtk-update-icon-cache` 或删除 kcache 文件都不会（分别 +2 / +0 / +0 MB）。
  调整内存分配器（`MALLOC_ARENA_MAX`、`MALLOC_MMAP_THRESHOLD_`、`MALLOC_TRIM_THRESHOLD_`）**没有帮助**（912 MB），
  所以不是堆碎片；目前找到的唯一办法是重启 plasmashell。
- 早期版本的 `post-apt-optimize`（以及经典的 `plasma-refresh` 辅助脚本）自己刷新缓存并运行 `kbuildsycoca6`，
  所以“修复”本身造成了膨胀（10 秒内 358 → 916 MB）。整个代码块已被移除；dpkg 触发器本来就会刷新系统缓存。
  脚本现在只负责监视，并在 plasmashell 膨胀时仅重启一次。
- `kdialog --passivepopup` 可能无限期阻塞；脚本在后台并配合 `timeout` 运行它。
- 发热测试（4 线程满载，120 秒，接电）：CPU 温度从 45 °C 升至约 61 °C 的平台（峰值 62 °C），频率稳定在约 3.0 GHz，
  没有降频，并在约 30 秒内回落到 42 °C。`cool-guard` 无需介入（阈值 68 °C）。关闭睿频时，
  `max_perf_pct` 只在约 70% 以下才会限制 CPU（`turbo_pct` = 30），因此接电时的上限是 70% 而不是 85%；设为 85% 时频率仍保持 3.0 GHz。
- `PL1_W`、`PL2_W`、`HOT`、`COOL` 可通过环境变量或直接编辑 `cool-guard` 修改。

## 电池配置与功耗目标

- 电池模式下 `cool-guard` 使用 PL1 12 W / PL2 18 W 与 60% 上限（交流电 70%）。可选的闭环功耗目标（`BAT_W_MAX`，默认关闭）通过降低 CPU 频率来限制总功耗；若证明 CPU 不是主因，则自动解除。
- 实测提示：打开大量应用时，将 CPU 压到下限仅节省约 0.5 W；请先检查系统中其他频率限制（旧规则在电量 <=50% 时锁定 800 MHz，反而增加功耗）。
