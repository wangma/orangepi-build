# Orange Pi 5 — 编译结果说明

> 归档日期：2026-11-25
> 完整过程与环境修复记录见上一级 `../README.md`

## 状态：✅ 完整 Ubuntu 镜像编译成功（未烧录）

### 本目录文件清单

| 文件 | 大小 | 说明 |
|---|---|---|
| `Orangepi5_1.2.2_ubuntu_jammy_server_linux6.1.99.img` | 2.3 GB | **可烧录 TF 卡的完整系统镜像** |
| `Orangepi5_1.2.2_ubuntu_jammy_server_linux6.1.99.img.sha` | 118 B | SHA256 校验文件 |
| `linux-image-current-rockchip-rk3588_1.2.2_arm64.deb` | 23 MB | 内核镜像包 |
| `linux-headers-current-rockchip-rk3588_1.2.2_arm64.deb` | 13 MB | 内核头文件包 |
| `linux-dtb-current-rockchip-rk3588_1.2.2_arm64.deb` | 99 KB | 设备树包（含 rk3588s-orangepi-5.dtb） |
| `linux-u-boot-current-orangepi5_1.2.2_arm64.deb` | 587 KB | Orange Pi 5 专用 U-Boot 包 |

### 镜像规格

- 板型：Orange Pi 5（Rockchip RK3588S）
- 系统：Ubuntu 22.04 LTS (jammy) server，无桌面环境
- 内核：Linux 6.1.99-rockchip-rk3588（分支 `current`）
- 镜像格式：DOS/MBR，单个 ext4 根分区，U-Boot 已写入起始扇区
- 构建耗时：54 分钟
- SHA256：`dc96cf2bc6fef1ec0d0d0d8bc99028d273c6333db2e49bb071898c24f4451e52`

### 校验镜像完整性

```bash
cd /home/orangepi/AI-Project/LinuxSystem/OrangePi5
sha256sum -c Orangepi5_1.2.2_ubuntu_jammy_server_linux6.1.99.img.sha
```

### 烧录（未执行，需要时参考）

```bash
# 先用 lsblk 确认 TF 卡设备名，例如 /dev/sdX
lsblk
sudo dd if=Orangepi5_1.2.2_ubuntu_jammy_server_linux6.1.99.img of=/dev/sdX bs=1M status=progress
sync
```

或使用 balenaEtcher 图形工具选择该 `.img` 文件烧录。

### 重新编译命令

```bash
cd /home/orangepi/orangepi-build
sudo ./build.sh BOARD=orangepi5 BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=no IGNORE_UPDATES=yes
```

产物位置：`/home/orangepi/orangepi-build/output/images/Orangepi5_1.2.2_ubuntu_jammy_server_linux6.1.99/`
