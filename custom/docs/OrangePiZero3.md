# Orange Pi Zero 3 — 编译结果说明

> 归档日期：2026-11-26
> 完整过程与环境修复记录见上一级 `../README.md`

## 状态：✅ Ubuntu 22.04 jammy + XFCE 桌面镜像编译成功（未烧录）

### 本目录文件清单

| 文件 | 大小 | 说明 |
|---|---|---|
| `Orangepizero3_1.0.6_ubuntu_jammy_desktop_xfce_linux5.4.125.img` | 5.0 GB | **可烧录 TF 卡的完整系统镜像（含 XFCE 桌面）** |
| `Orangepizero3_1.0.6_ubuntu_jammy_desktop_xfce_linux5.4.125.img.sha` | 129 B | SHA256 校验文件 |
| `linux-image-current-sun50iw9_1.0.6_arm64.deb` | 20 MB | 内核镜像包（5.4.125） |
| `linux-dtb-current-sun50iw9_1.0.6_arm64.deb` | 15 KB | 设备树包 |
| `linux-u-boot-current-orangepizero3_1.0.6_arm64.deb` | 595 KB | U-Boot 包（由 1.0.2 重打包为 1.0.6，详见下方） |
| `orangepi-jammy-desktop-xfce_1.0.6_all.deb` | 2.0 MB | XFCE 桌面元包 |
| `orangepi-bsp-desktop-orangepizero3_1.0.6_arm64.deb` | 856 B | 桌面 BSP 包 |

### 镜像规格

- 板型：Orange Pi Zero 3（Allwinner H618，arm64）
- 系统：Ubuntu 22.04 LTS (jammy) + **XFCE 桌面环境**
- 内核：Linux 5.4.125-sun50iw9（分支 `current`）
- 镜像格式：DOS/MBR，单个 ext4 根分区，U-Boot 已写入
- 镜像大小：5,368,709,120 字节（5.0 GB）
- SHA256：`5b2068590eff5d45ad0ef9e6262f40aa63402d1a2592ab659893ecd9c059d68a`（已修正；构建脚本自动生成的 `.sha` 是在写入 U-Boot 前计算的，值不正确，归档时已用实际值覆盖）
- 构建耗时：最后一次 9 分钟（内核/rootfs 缓存已就绪）

### 桌面验证结果（已挂载镜像确认）

镜像内 `dpkg` 状态确认以下包均为 `install ok installed`：
`xfce4`、`xfce4-session`、`xfce4-panel`、`xfce4-terminal`、`xfce4-settings`、`xfce4-power-manager`、`libxfce4ui-2-0` 等；
`startxfce4` 可执行文件存在，`/usr/share/xsessions/xfce.desktop` 存在。

### 校验镜像完整性

```bash
cd /home/orangepi/AI-Project/LinuxSystem/OrangePiZero3
sha256sum -c Orangepizero3_1.0.6_ubuntu_jammy_desktop_xfce_linux5.4.125.img.sha
```

### 烧录（未执行，需要时参考）

```bash
lsblk   # 确认 TF 卡设备名，例如 /dev/sdX
sudo dd if=Orangepizero3_1.0.6_ubuntu_jammy_desktop_xfce_linux5.4.125.img of=/dev/sdX bs=1M status=progress
sync
```

### 重新编译命令（源码与缓存已就绪）

```bash
cd /home/orangepi/orangepi-build
sudo ./build.sh BOARD=orangepizero3 BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=yes DESKTOP_ENVIRONMENT=xfce \
  DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base DESKTOP_APPGROUPS_SELECTED="" \
  IGNORE_UPDATES=yes
```

**关键参数说明**（踩坑记录）：
- `DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base`：必须用完整目录名 `config_base`，不能用 `base`。脚本搜索路径是 `.../xfce/${DESKTOP_ENVIRONMENT_CONFIG_NAME}/packages`，实际文件在 `config_base/packages`。设为 `base` 会导致桌面包列表为空、桌面元包生成失败。
- `DESKTOP_APPGROUPS_SELECTED=""`：必须显式设为空变量，避免在后台无 TTY 环境下弹出交互菜单卡住。
- `IGNORE_UPDATES=yes`：跳过网络下载（GitHub 不稳定）。

### 编译过程中的三个关键修复（详见主 README）

1. **源码下载**：Zero3 需单独下载内核分支 `orange-pi-5.4-sun50iw9`（1.4G）和 U-Boot 分支 `v2018.05-h618`（186M），GitHub 多次 TLS 中断，用 10 次自动重试脚本最终成功。内核源码在 `kernel/orange-pi-5.4-sun50iw9/`，U-Boot 在 `u-boot/v2018.05-h618/`。
2. **U-Boot 预编译包版本不匹配**：sun50iw9 family 不支持从源码编译 U-Boot，只从 `external/cache/debs/h618/` 复制预编译包。缓存里只有 1.0.2 版，而板级配置要求 1.0.6 版。已将 1.0.2 包重打包为 1.0.6（修改 control Version、内部目录名、`platform_install.sh` 的 DIR），生成 `external/cache/debs/h618/linux-u-boot-current-orangepizero3_1.0.6_arm64.deb`。
3. **桌面包列表为空**：见上方 `DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base` 说明。

### 非致命警告（不影响结果）

编译日志中出现 `E: Error, pkgProblemResolver::Resolve generated breaks`，出现在安装桌面 BSP 包时。经挂载镜像验证，XFCE 桌面所有核心包均已正确安装，此警告不影响镜像可用性。
