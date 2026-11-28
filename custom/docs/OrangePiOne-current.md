# Orange Pi One — 编译结果说明

> 归档日期：2026-11-27
> 编译前基线见上一级 `../BASELINE-OrangePiOne.md`（含全部踩坑与补丁）

## 状态：✅ Ubuntu 22.04 jammy + XFCE 桌面镜像编译成功（未烧录）

### 本目录文件清单

| 文件 | 大小 | 说明 |
|---|---|---|
| `Orangepione_3.0.8_ubuntu_jammy_desktop_xfce_linux5.4.65.img` | 3.3 GB | **可烧录 TF 卡的完整系统镜像（含 XFCE 桌面）** |
| `Orangepione_3.0.8_ubuntu_jammy_desktop_xfce_linux5.4.65.img.sha` | 126 B | SHA256 校验文件（已修正为写入 U-Boot 后的实际值） |
| `linux-image-current-sunxi_3.0.8_armhf.deb` | 36 MB | 内核镜像包（5.4.65，armhf） |
| `linux-headers-current-sunxi_3.0.8_armhf.deb` | 11 MB | 内核头文件包 |
| `linux-dtb-current-sunxi_3.0.8_armhf.deb` | 211 KB | 设备树包 |
| `linux-u-boot-current-orangepione_3.0.8_armhf.deb` | 217 KB | U-Boot 包 |

### 镜像规格

- 板型：Orange Pi One（Allwinner H3，512MB RAM，**armhf 32 位**）
- 系统：Ubuntu 22.04 LTS (jammy) + **XFCE 桌面环境**
- 内核：Linux 5.4.65-sunxi（分支 `current`）
- 镜像格式：DOS/MBR，分区起始扇区 8192，U-Boot 已写入
- 镜像大小：约 3.3 GB
- SHA256：`c96d25df419b037dd19dc7f30111b65b0538f7c9a913274666e11684ae9e236b`
- 构建耗时：52 分钟

### 桌面验证结果（已挂载镜像确认）

镜像内 `dpkg` 状态确认有 **12 个 xfce 相关包**，`xfce4-session` 状态为 `install ok installed`，`startxfce4` 可执行文件存在。

验证方法（挂载偏移为 8192×512）：
```bash
sudo mount -o loop,offset=$((8192*512)) <img> /mnt/check
grep -A2 "^Package: xfce4-session$" /mnt/check/var/lib/dpkg/status
sudo umount /mnt/check
```

### 校验镜像完整性

```bash
cd /home/orangepi/AI-Project/LinuxSystem/OrangePiOne
sha256sum -c Orangepione_3.0.8_ubuntu_jammy_desktop_xfce_linux5.4.65.img.sha
```

### 烧录（未执行，需要时参考）

```bash
lsblk   # 确认 TF 卡设备名，例如 /dev/sdX
sudo dd if=Orangepione_3.0.8_ubuntu_jammy_desktop_xfce_linux5.4.65.img of=/dev/sdX bs=1M status=progress
sync
```

### 重新编译命令（完整前置条件见基线文档）

```bash
cd /home/orangepi/orangepi-build
sudo ./build.sh BOARD=orangepione BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=yes DESKTOP_ENVIRONMENT=xfce \
  DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base DESKTOP_APPGROUPS_SELECTED="" \
  UBOOT_COMPILER=arm-linux-gnueabihf- KERNEL_COMPILER=arm-linux-gnueabihf- \
  SKIP_EXTERNAL_TOOLCHAINS=yes IGNORE_UPDATES=yes
```

前置条件（缺一不可，详见 `../BASELINE-OrangePiOne.md`）：
1. **已应用补丁** `../arm64-cross-compile-armhf.patch`（让 arm64 主机可交叉编译 armhf 内核）：
   ```bash
   cd /home/orangepi/orangepi-build
   patch -p1 < /home/orangepi/AI-Project/LinuxSystem/arm64-cross-compile-armhf.patch
   ```
2. 源码 `kernel/orange-pi-5.4/`（commit `018b9c0bc`）与 `u-boot/v2020.04/`（commit `c97dbbca`）已就绪。
3. defconfig `external/config/kernel/linux-sunxi-current.config` 已关闭 `CONFIG_AC200_PHY`（修复备份：`../orangepione-kernel-config-fixed.config`；GCC 11 下该驱动头文件声明被注释导致编译失败）。
4. 工具链用 `arm-linux-gnueabihf-`（Ubuntu 官方，非 Armbian 的 `arm-none-linux-gnueabihf-`）。

### 编译过程中解决的四个关键问题

1. **工具链名称**：默认 `arm-none-linux-gnueabihf-gcc` 不存在，改用 `arm-linux-gnueabihf-`。
2. **架构限制**：构建脚本只允许原生编译或 amd64 主机交叉编译，arm64 主机编 armhf 被拒绝——通过补丁扩展架构判断解决。
3. **ac200 驱动编译错误**：Linux 5.4 源码 `include/linux/mfd/ac200.h` 里 `ac200_reg_write/mod` 声明被注释，GCC 11 报隐式声明错误——关闭 `CONFIG_AC200_PHY` 驱动解决。
4. **SHA256 时机**：构建脚本在写入 U-Boot 前计算 SHA，值偏小——归档时用实际值覆盖。

### 非致命警告

- `stty: 'standard input': Inappropriate ioctl for device`（后台无 TTY，无害）
- `/proc/sys/fs/binfmt_misc: mount point does not exist`（但 qemu-arm-static 正常工作，armhf rootfs 构建成功）
