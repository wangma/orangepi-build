# Orange Pi 5 Plus — 编译结果说明

> 归档日期：2026-11-29
> 完整过程与环境修复记录见上一级 `../README.md`

## 状态：✅ 完整 Ubuntu 镜像编译成功（未烧录）

### 本目录文件清单

| 文件 | 大小 | 说明 |
|---|---|---|
| `Orangepi5plus_1.2.2_ubuntu_jammy_server_linux6.1.99.img` | 2.3 GB | **可烧录 TF 卡的完整系统镜像** |
| `Orangepi5plus_1.2.2_ubuntu_jammy_server_linux6.1.99.img.sha` | 122 B | SHA256 校验文件（已修正） |
| `linux-image-current-rockchip-rk3588_1.2.2_arm64.deb` | 22 MB | 内核镜像包（与 Orange Pi 5 共用） |
| `linux-headers-current-rockchip-rk3588_1.2.2_arm64.deb` | 13 MB | 内核头文件包（共用） |
| `linux-dtb-current-rockchip-rk3588_1.2.2_arm64.deb` | 98 KB | 设备树包（共用） |
| `linux-u-boot-current-orangepi5plus_1.2.2_arm64.deb` | 525 KB | **5 Plus 专用 U-Boot 包** |

### 镜像规格

- 板型：Orange Pi 5 Plus（Rockchip RK3588）
- 系统：Ubuntu 22.04 LTS (jammy) server，无桌面环境
- 内核：Linux 6.1.99-rockchip-rk3588（分支 `current`）
- 镜像格式：DOS/MBR，分区起始扇区 **61440**（与 Orange Pi 5 的 40960 不同），U-Boot 已写入
- 镜像大小：约 2.3 GB
- SHA256：`545b15637fde74ac19db35ac22df1a8f056cd42d8fdb822a1c6abdbff238f9b0`
- 构建耗时：9 分钟（源码与 rootfs 缓存已就绪）

### 已验证

- 挂载镜像（偏移 `61440*512`）确认：
  - `/etc/os-release`：`PRETTY_NAME="Orange Pi 1.2.2 Jammy"`
  - `/lib/modules/6.1.99-rockchip-rk3588/` 存在
  - `/boot/` 下有 `Image`、`initrd.img-6.1.99-rockchip-rk3588`、`dtb/`、`boot.scr` 等
- `sha256sum -c *.img.sha` 通过

### 校验镜像完整性

```bash
cd /home/orangepi/AI-Project/LinuxSystem/OrangePi5Plus
sha256sum -c Orangepi5plus_1.2.2_ubuntu_jammy_server_linux6.1.99.img.sha
```

### 烧录（未执行）

```bash
lsblk
sudo dd if=Orangepi5plus_1.2.2_ubuntu_jammy_server_linux6.1.99.img of=/dev/sdX bs=1M status=progress
sync
```

### 重新编译命令

```bash
cd /home/orangepi/orangepi-build
sudo ./build.sh BOARD=orangepi5plus BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=no IGNORE_UPDATES=yes
```

### 与 Orange Pi 5 的关系

5 Plus 和 5 同属 `rockchip-rk3588` family：
- **共用**：内核源码、内核 defconfig、内核 `.deb` 包（`linux-image/headers/dtb-current-rockchip-rk3588`，按 family 命名）
- **不共用**：U-Boot defconfig（`orangepi_5_plus_defconfig`）、DTB（`rk3588-orangepi-5-plus.dtb`）、U-Boot `.deb` 包（按板名命名）、镜像文件名
- 切换 BOARD 编译时内核包会互相覆盖（内容相同，无影响）

### 历史说明

2026-11-24 曾只编译过 5 Plus 内核（4 个 `.deb`），但没有完整镜像；2026-11-29 补编了完整镜像。之前的内核包在后续编译中被 `CLEAN_LEVEL="debs,oldcache"` 清理，但内容已被本目录的内核包覆盖（两者相同）。
