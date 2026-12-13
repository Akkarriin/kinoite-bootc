# kinoite-bootc

基于原生 **Fedora Linux 45 Kinoite (`quay.io/fedora-ostree-desktops/kinoite:45`)** 定制的自建 `bootc` 镜像，由 GitHub Actions 自动构建并托管在 GHCR。

## 镜像定制内容

- **基础与安全基线**
  - 完整保留 Fedora 45 官方签名内核（配合 UEFI Secure Boot + TPM 2.0 满足 Easy Anti-Cheat Linux v2 信任链）
  - 通过 `/usr/lib/bootc/kargs.d/10-eac-security.toml` 固化内核参数：`sysctl.kernel.kexec_load_disabled=1 lockdown=integrity iommu.passthrough=0 amd_iommu=on intel_iommu=on`
  - 保留 `e2fsprogs`（`mke2fs`）并启用 `systemd-sysext.service`，供 `easyanticheat_eos` 在只读 `/usr` 下自动生成 `/var/lib/extensions/easyanticheat_eos.raw`
- **系统层新增组件**
  - 输入法：`fcitx5`、`fcitx5-chinese-addons`、`fcitx5-rime`、`librime-lua`、`librime-octagram`、`kcm-fcitx5`
  - 截图与离线 OCR：`lumine-capture`（来自官方 Copr `netflate/lumine-capture`，内置 PP-OCRv5，替代 Spectacle）
  - 游戏与安卓容器：`steam-devices`（手柄 udev 规则，Steam 交由 Flatpak 管理，镜像保持纯 64 位无 RPM Fusion）、`waydroid`（已启用 `waydroid-container.service`）、`bubblewrap`
  - 基础工具与 Rust 宿主编译支持：`zsh`、`wl-clipboard`、`lsof`、`mtr`、`gcc`、`gcc-c++`、`make`、`mold`、`pkgconf-pkg-config`、`openssl-devel`
  - 预置 Homebrew：集成 `ghcr.io/ublue-os/brew:latest`，仅启用首次开机离线解压服务 `brew-setup.service`（已关闭后台自动更新定时器）
- **移除的预装软件**
  - Firefox、IBus、Akonadi/KMail、Discover 软件中心、Plasma Welcome、Spectacle、KWrite、KRfb、KFind、KCharSelect、KDebugSettings、KJournald、KHelpCenter、Filelight、KDE Partition Manager、无障碍语音组件等（保留 KDE Connect、Ark、Dolphin、Konsole 等核心组件）

## 切换与更新

1. 先安装官方 Fedora Kinoite 45（或任何兼容 `bootc` 的 Fedora Atomic 系统）。
2. 切换到本镜像并重启：
   ```bash
   sudo bootc switch ghcr.io/akkarriin/kinoite-bootc:45
   sudo systemctl reboot
   ```
3. 日常更新（如国内直连 GHCR 较慢，可先配置系统代理再更新）：
   ```bash
   sudo bootc upgrade
   ```
4. 验证 EAC Linux v2 就绪状态：
   ```bash
   mokutil --sb-state
   cat /proc/cmdline
   systemd-sysext status
   systemctl status easyanticheat_eos.socket
   ```
