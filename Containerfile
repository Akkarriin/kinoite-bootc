FROM quay.io/fedora-ostree-desktops/kinoite:45

LABEL org.opencontainers.image.source="https://github.com/Akkarriin/kinoite-bootc"
LABEL org.opencontainers.image.description="Custom Fedora 45 Kinoite bootc image with Fcitx5 Rime, Steam, Waydroid, Homebrew, EAC Linux v2 baseline, and Rust/C build essentials"
LABEL org.opencontainers.image.licenses="MIT"

# 1. 固化 EAC Linux v2 所需的内核安全基线参数（保留 Fedora 官方原版签名内核）
COPY kargs.d/10-eac-security.toml /usr/lib/bootc/kargs.d/10-eac-security.toml

# 2. 集成 Universal Blue 官方 Homebrew 离线组件（首次开机由 brew-setup.service 自动解压到 /var/home/linuxbrew/.linuxbrew）
COPY --from=ghcr.io/ublue-os/brew:latest /system_files /

# 3. 精简预装软件 + 同步用户态依赖 + 安装系统层必备组件
RUN set -euo pipefail; \
    REMOVE_CANDIDATES=( \
        firefox firefox-langpacks fedora-bookmarks \
        ibus ibus-libpinyin ibus-typing-booster ibus-anthy ibus-chewing \
        kmail kaddressbook korganizer akonadi-server \
        dragon elisa-player gwenview okular kolourpaint \
        kmahjongg kmines kpat neochat \
        libreoffice-core \
        orca brltty speech-dispatcher \
        plasma-discover plasma-welcome \
        spectacle \
        kwrite krfb kfind kcharselect \
        kdebugsettings kjournald khelpcenter \
        filelight kde-partitionmanager \
    ); \
    TO_REMOVE=(); \
    for pkg in "${REMOVE_CANDIDATES[@]}"; do \
        if rpm -q "$pkg" &>/dev/null; then \
            TO_REMOVE+=("$pkg"); \
        fi; \
    done; \
    if [ "${#TO_REMOVE[@]}" -gt 0 ]; then \
        dnf5 -y remove "${TO_REMOVE[@]}"; \
    fi; \
    \
    # 先同步全部用户态软件包（排除内核与引导组件，保留基础镜像的官方签名内核与 EAC v2 基线）
    # 防止后续 dnf5 install 从 updates 源拉取新版库（如 kf6-kio-widgets）引发部分升级导致 ABI 错位
    dnf5 -y upgrade \
        --exclude='kernel,kernel-core,kernel-modules*,kernel-tools*,kernel-uki*,shim*,grub2*'; \
    \
    # 安装 fedora-workstation-repositories 以提供 rpmfusion-nonfree-steam 源，并临时接入 LumineCapture 官方 Copr
    dnf5 -y install fedora-workstation-repositories; \
    curl -fsSL "https://copr.fedorainfracloud.org/coprs/netflate/lumine-capture/repo/fedora-45/netflate-lumine-capture-fedora-45.repo" \
        -o /etc/yum.repos.d/_copr_lumine-capture.repo; \
    \
    # 一次性安装系统层组件（仅临时启用 rpmfusion-nonfree-steam 与 LumineCapture Copr，不残留第三方源配置）
    dnf5 -y --enablerepo=rpmfusion-nonfree-steam install \
        # 中文输入法（需与 KDE Plasma 同层）
        fcitx5 fcitx5-chinese-addons fcitx5-rime \
        librime-lua librime-octagram kcm-fcitx5 \
        # 截图与离线 PP-OCRv5（替代 Spectacle）
        lumine-capture \
        # 游戏与安卓容器
        steam waydroid \
        # UU 加速器 rootless 网络隔离 + EAC Linux v2 sysext 必需依赖
        passt bubblewrap e2fsprogs \
        # 日常基础工具
        zsh wl-clipboard lsof mtr \
        # 轻量通用 C/C++ 编译与链接链（配合 mise/rustup 宿主机直接编译 Rust）
        gcc gcc-c++ make mold pkgconf-pkg-config openssl-devel; \
    rm -f /etc/yum.repos.d/_copr_lumine-capture.repo; \
    \
    # 启用 Waydroid、systemd-sysext（供 easyanticheat_eos 生成 .raw 扩展）及 Homebrew 首次开机解压服务
    # 故意不启用 brew-update.timer / brew-upgrade.timer，避免国内后台无代理自动更新失败
    systemctl enable waydroid-container.service systemd-sysext.service brew-setup.service; \
    systemctl disable brew-update.timer brew-upgrade.timer || true; \
    \
    # 清理构建期缓存与临时文件
    dnf5 clean all; \
    rm -rf /var/cache/libdnf5/* /var/tmp/* /tmp/*

# 4. 校验登录管理器、桌面及输入法关键二进制的动态库符号解析，防止部分升级导致黑屏
RUN set -euo pipefail; \
    for bin in \
        /usr/libexec/plasma-login-greeter \
        /usr/bin/plasma-login-wallpaper \
        /usr/bin/plasmashell \
        /usr/bin/kwin_wayland \
        /usr/bin/fcitx5 \
        /usr/bin/lumine-capture; do \
        test -x "$bin"; \
        out="$(ldd -r "$bin" 2>&1)"; \
        if printf '%s\n' "$out" | grep -E 'undefined symbol|not found'; then \
            echo "ERROR: broken dynamic linkage in $bin" >&2; \
            exit 1; \
        fi; \
    done

# 5. 验证镜像符合 bootc 启动规范
RUN bootc container lint
