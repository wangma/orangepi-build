# Orange Pi One — legacy（内核 3.4.113）桌面镜像

> 归档日期：2026-11-28
> 编译动机：之前 5.4 内核镜像（上级目录）烧录后无法启动，改用 legacy 分支（3.4.113）尝试解决。
> 注意：当前构建系统不支持 xenial（标记 eos，无桌面配置），因此使用 **bionic（Ubuntu 18.04）** 替代你提到的 `2.1.0_ubuntu_xenial_desktop_linux3.4.113`。

## 状态：✅ 编译成功（未烧录）

### 镜像规格

| 项目 | 值 |
|---|---|
| 镜像 | `Orangepione_3.0.8_ubuntu_bionic_desktop_xfce_linux3.4.113.img` |
| 大小 | 2.3 GB |
| SHA256 | `4e1b22419fe389fe04a3fd7e32eca8215a782cd5de78b445d0bc498ba048fb27` |
| 系统 | Ubuntu 18.04 bionic + XFCE 桌面 |
| 内核 | Linux 3.4.113-sun8i（legacy 分支） |
| U-Boot | v2018.05-sun8i-linux3.4 |

**文件名说明**：`3.0.8` 是当前 orangepi-build 的构建 REVISION（见 `scripts/main.sh:45`），与你期望的 `2.1.0` 不同，但这只是版本号，不影响启动。内核版本 `3.4.113` 才是关键。

### 已验证

- 挂载镜像（偏移 `8192*512`）确认：9 个 xfce 包安装，`xfce4-session` 状态 `install ok installed`
- 内核模块目录：`/lib/modules/3.4.113-sun8i/` 存在
- `sha256sum -c *.img.sha` 通过

### 目录文件

| 文件 | 说明 |
|---|---|
| `Orangepione_3.0.8_ubuntu_bionic_desktop_xfce_linux3.4.113.img` | 完整系统镜像 |
| `.img.sha` | SHA256（已修正为 U-Boot 写入后的实际值） |
| `linux-image-legacy-sun8i_3.0.8_armhf.deb` | 内核镜像包 |
| `linux-headers-legacy-sun8i_3.0.8_armhf.deb` | 内核头文件 |
| `linux-u-boot-legacy-orangepione_3.0.8_armhf.deb` | U-Boot 包 |

### 重新编译命令

```bash
cd /home/orangepi/orangepi-build
sudo ./build.sh BOARD=orangepione BRANCH=legacy BUILD_OPT=image \
  RELEASE=bionic BUILD_DESKTOP=yes DESKTOP_ENVIRONMENT=xfce \
  DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base DESKTOP_APPGROUPS_SELECTED="" \
  UBOOT_COMPILER=arm-linux-gnueabihf- KERNEL_COMPILER=arm-linux-gnueabihf- \
  SKIP_EXTERNAL_TOOLCHAINS=yes IGNORE_UPDATES=yes
```

源码：`kernel/orange-pi-3.4-sun8i/`（commit `0a823f9d`）、`u-boot/v2018.05-sun8i-linux3.4/`（commit `7621a25`）。

### ⚠️ 编译前置条件（必须，均在 `LinuxSystem/` 根目录归档）

这台机器是 **arm64 主机交叉编译 armhf 目标**，且工具链是 GCC 11，而 legacy 代码来自 2013-2018 年，需要以下补丁（均已应用到当前源码并归档）：

| 补丁文件 | 应用到 | 作用 |
|---|---|---|
| `arm64-cross-compile-armhf.patch` | `scripts/compilation.sh` | 允许 arm64 主机交叉编译 armhf（之前 5.4 编译时打的，仍需保留） |
| `legacy-uboot-gcc11.patch` | `u-boot/v2018.05-sun8i-linux3.4/` | ① `-march=armv7-a -marm` 替代失效的 cc-option ② `HOSTCFLAGS += -fcommon` 修 dtc yylloc ③ DTB `#include` 去反斜杠 |
| `legacy-kernel-gcc11.patch` | `kernel/orange-pi-3.4-sun8i/` | ① 新增 `compiler-gcc11.h`（从 gcc5 复制）② `-march=armv7-a -marm` ③ 禁用 `__asmeq` ④ brom/Makefile 加 `-mfpu=vfpv3` |
| `legacy-ver-parse.patch` | `scripts/distributions.sh` | 修复 `Source: linux-upstream` 导致 initramfs 找不到内核的问题 |
| `bionic-cli-config.tar.gz` | `external/config/cli/bionic/` | bionic 缺失的 debootstrap packages/components 和 CLI/桌面包列表 |

### 编译时踩坑完整记录

1. U-Boot 工具链：`arm-none-linux-gnueabihf-` 不存在 → 用 `arm-linux-gnueabihf-`
2. arm64 主机编 armhf 被脚本拒绝 → arm64-cross-compile 补丁
3. U-Boot `-march=armv5` GCC 11 不认 → armv5t → 最终 armv7-a -marm
4. dtc `yylloc` 多重定义（gcc10+ -fno-common）→ `-fcommon`
5. U-Boot DTB `\#include` GCC 11 cpp 不展开 → 去反斜杠
6. binman 节点缺失（因为我一度禁用了 dtsi 注入）→ 恢复注入 + 修 include
7. 内核 `compiler-gcc11.h` 缺失 → 从 gcc5 复制
8. 内核 `cpsie i`/`dmb sy` → armv7-a -marm
9. 内核 `__asmeq` 触发 `.err` → 禁用宏
10. 内核 `-mfloat-abi` 冲突 → brom/Makefile 单独加 `-mfpu=vfpv3`
11. bionic `DEBOOTSTRAP_LIST` 为空 → 补 packages 文件
12. bionic `DEBOOTSTRAP_COMPONENTS` 为空 → 补 components 文件
13. initramfs `No kernel installed for version upstream` → VER 解析修复

### 烧录（未执行）

```bash
sudo dd if=Orangepione_3.0.8_ubuntu_bionic_desktop_xfce_linux3.4.113.img of=/dev/sdX bs=1M status=progress
sync
```
