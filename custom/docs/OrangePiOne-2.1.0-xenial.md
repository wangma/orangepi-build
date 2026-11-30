# Orange Pi One — 2.1.0 xenial 镜像（B 方案）

> 编译日期：2026-12-01
> 代码基线：官方构建系统历史提交 `04ecc49`（2020-12-21，REVISION=2.1.0）
> 本地分支：`legacy-2.1.0-xenial`

## 状态：✅ 编译成功，待烧录测试

### 文件清单

| 文件 | 大小 | 说明 |
|---|---|---|
| `Orangepione_2.1.0_ubuntu_xenial_desktop_linux3.4.113.img` | 2.0 GB | 完整系统镜像（XFCE 桌面） |
| `Orangepione_2.1.0_ubuntu_xenial_desktop_linux3.4.113.img.sha` | 123 B | SHA256 校验文件 |

### 镜像规格

- 板型：Orange Pi One（Allwinner H3，512MB RAM，armhf）
- 系统：Ubuntu 16.04.7 LTS (xenial) + XFCE 桌面
- 内核：Linux 3.4.113-sun8i（legacy 分支）
- 镜像格式：DOS/MBR，分区起始扇区 8192，U-Boot 已写入（eGON 签名确认）
- SHA256：`107ad0db7db195cfcc8ee527a848a8a71245ba87c78237e847b449dc39882724`
- 编译耗时：30 分钟

### 与官方镜像的关系

此镜像文件名与用户已知能启动的官方镜像 `Orangepione_2.1.0_ubuntu_xenial_desktop_linux3.4.113.7z` **完全一致**（仅压缩格式不同）。

### 编译背景

3.0.8 代码基线的镜像烧录后均存在问题：
- 5.4 jammy 桌面：完全无法进入系统
- 3.4 bionic 桌面：可进系统但有错误
- 3.4 bionic 终端版：可加载内核但仍出错

因此切换到 2.1.0 xenial 基线（官方提交 `04ecc49`），这是官方历史中 REVISION=2.1.0 且支持 orangepione legacy 3.4 的版本。

### 2.1.0 分支的必要修改（已提交在本地分支 `legacy-2.1.0-xenial`）

| 修改 | 文件 | 原因 |
|------|------|------|
| 允许 arm64 主机 | `scripts/general.sh` | 原脚本强制要求 amd64 |
| 工具链版本检测兼容 `10` 格式 | `scripts/compilation.sh` | gcc-10 的 `-dumpversion` 输出纯整数 `10`，原正则要求 `X.Y` |
| arm64 回退系统工具链 | `scripts/compilation.sh` | x86_64 工具链在 arm64 无法执行；`prepare_host` 会删除自定义 toolchains 目录 |
| GCC11 兼容补丁 | `external/patch/kernel/sun8i-legacy/`、`external/patch/u-boot/u-boot-sun8i-legacy/` | 与 3.0.8 分支相同，自动应用 |
| 跳过主机 OS 检查 | 编译参数 `NO_HOST_RELEASE_CHECK=yes` | 2.1.0 只认 bionic/focal 等，我们是 jammy |

### 编译命令

```bash
cd /home/orangepi/orangepi-build
git checkout legacy-2.1.0-xenial
sudo ./build.sh BOARD=orangepione BRANCH=legacy BUILD_OPT=image \
  RELEASE=xenial BUILD_DESKTOP=yes \
  UBOOT_COMPILER=arm-linux-gnueabihf- KERNEL_COMPILER=arm-linux-gnueabihf- \
  IGNORE_UPDATES=yes NO_HOST_RELEASE_CHECK=yes
```

注意：`IGNORE_UPDATES=yes` 时需预先准备 `external/cache/sources/sunxi-tools`（从 `github.com/linux-sunxi/sunxi-tools` clone）。

### 验证结果（挂载镜像确认）

- ✅ `/etc/os-release`：Ubuntu 16.04.7 LTS xenial，`PRETTY_NAME="Orange Pi 2.1.0 Xenial"`
- ✅ XFCE 桌面：`/usr/share/xsessions/xfce.desktop` 存在
- ✅ U-Boot：镜像起始处有 `eGON` 签名
- ✅ `/boot/initrd.img-3.4.113-sun8i` 存在
- ✅ 内核 deb 包含 `vmlinuz-3.4.113-sun8i`、`config-3.4.113-sun8i` 和完整模块
- ⏳ **待烧录到测试板验证是否能启动**

### 烧录命令

```bash
sudo dd if=Orangepione_2.1.0_ubuntu_xenial_desktop_linux3.4.113.img of=/dev/sdX bs=4M status=progress conv=fsync
```
