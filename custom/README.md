# 自定义分支：armhf 交叉编译与 legacy 3.4 构建修复

本分支基于官方 `next` 分支提交 `bdba421984211da19191dc6ac6818a247817335f`，用于在 arm64 主机上交叉编译 armhf 目标，并修复 legacy（内核 3.4.113）+ bionic 桌面镜像的构建问题。

## 改动清单

### 1. `scripts/compilation.sh`
允许 arm64 主机交叉编译 armhf。原脚本只接受 `amd64` 主机，现将 `arm64` 纳入分支，并在找不到外部工具链时回退到系统 `/usr/bin`（需预装 `arm-linux-gnueabihf-gcc`）。

### 2. `scripts/distributions.sh`
修复 legacy 内核 deb 的 `Source: linux-upstream` 导致 `VER` 解析为 `upstream`、initramfs 构建失败的问题。当解析结果为 `upstream` 时，改从 `Description` 字段提取真实版本（如 `3.4.113-sun8i`）。

### 3. `external/config/kernel/linux-sunxi-current.config`
关闭 `CONFIG_AC200_PHY`（AC200 PHY 驱动在 GCC11 下存在隐式声明错误）。

### 4. `external/config/cli/bionic/`（替换原指向 `focal` 的符号链接）
为 bionic 提供独立的 debootstrap 配置（`components`、`packages`）和 CLI/桌面包列表，使 legacy bionic 镜像可以正常构建。

### 5. `custom/patches/`
| 补丁 | 用途 |
|------|------|
| `arm64-cross-compile-armhf.patch` | 与第 1 项对应，便于单独应用 |
| `legacy-ver-parse.patch` | 与第 2 项对应，便于单独应用 |
| `legacy-uboot-gcc11.patch` | legacy U-Boot 的 GCC11 兼容修复（`-fcommon`、`armv7-a -marm`、dtc include） |
| `legacy-kernel-gcc11.patch` | Linux 3.4 内核的 GCC11 兼容修复（`compiler-gcc11.h`、FPU、`__asmeq`） |

前两个补丁已直接体现在脚本改动中；后两个补丁需在源码下载后手动应用到 `u-boot/` 和 `kernel/` 目录。

## 构建命令

前置条件：arm64 主机（Ubuntu 22.04 jammy），安装 `arm-linux-gnueabihf-gcc`。

### Orange Pi One（current 5.4 + jammy XFCE 桌面）
```bash
sudo ./build.sh BOARD=orangepione BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=yes DESKTOP_ENVIRONMENT=xfce \
  DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base DESKTOP_APPGROUPS_SELECTED="" \
  UBOOT_COMPILER=arm-linux-gnueabihf- KERNEL_COMPILER=arm-linux-gnueabihf- \
  SKIP_EXTERNAL_TOOLCHAINS=yes IGNORE_UPDATES=yes
```

### Orange Pi One（legacy 3.4.113 + bionic XFCE 桌面）
需先应用 `custom/patches/legacy-uboot-gcc11.patch` 和 `custom/patches/legacy-kernel-gcc11.patch` 到对应源码目录。
```bash
sudo ./build.sh BOARD=orangepione BRANCH=legacy BUILD_OPT=image \
  RELEASE=bionic BUILD_DESKTOP=yes DESKTOP_ENVIRONMENT=xfce \
  DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base DESKTOP_APPGROUPS_SELECTED="" \
  UBOOT_COMPILER=arm-linux-gnueabihf- KERNEL_COMPILER=arm-linux-gnueabihf- \
  SKIP_EXTERNAL_TOOLCHAINS=yes IGNORE_UPDATES=yes
```

### Orange Pi 5 Plus（jammy server）
```bash
sudo ./build.sh BOARD=orangepi5plus BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=no IGNORE_UPDATES=yes
```

## 与上游同步

本仓库 remote 配置：
- `origin`：`git@github.com:wangma/orangepi-build.git`（自己的 fork）
- `upstream`：官方 `orangepi-xunlong/orangepi-build`

同步官方更新并合并到本分支：
```bash
git fetch upstream
git checkout custom/armhf-legacy-fixes
git merge upstream/next        # 或 git rebase upstream/next
git push origin custom/armhf-legacy-fixes
```

建议先在本地验证构建再推送。

## 发布说明（方案 A：只发布源码，不分发镜像）

本仓库**不包含**编译好的镜像文件（单文件 2-5GB，超过 GitHub Release 单资产 2GB 限制）。镜像需按上述命令自行编译。

`custom/docs/` 收录了完整的可复现资料：

| 文档 | 内容 |
|------|------|
| `BASELINE-OrangePiOne.md` | Orange Pi One 编译基线（工具链、内核版本、参数说明、踩坑记录） |
| `IMAGES-INDEX.md` | 5 个镜像的总索引、状态、SHA256 汇总 |
| `OrangePiOne-current.md` | Orange Pi One 5.4 jammy XFCE 镜像说明 |
| `OrangePiOne-legacy.md` | Orange Pi One 3.4.113 bionic XFCE 镜像说明（解决启动问题） |
| `OrangePi5.md` / `OrangePi5Plus.md` / `OrangePiZero3.md` | 其余板卡镜像说明 |
| `*.img.sha` | 5 个镜像的 SHA256 校验文件（用于验证自行编译结果） |

烧录前请用 `sha256sum -c <文件>.sha` 核对自行编译产物是否与基线一致。

## 源码来源与离线备选

本仓库**只包含构建脚本、补丁与文档**，不包含内核/U-Boot 源码本身。构建时脚本会从官方仓库拉取源码：

| 组件 | 来源 | 分支 |
|------|------|------|
| 内核 3.4（legacy） | `github.com/orangepi-xunlong/linux-orangepi.git` | `orange-pi-3.4-sun8i` |
| U-Boot 2018.05（legacy） | `github.com/orangepi-xunlong/u-boot-orangepi.git` | `v2018.05-sun8i-linux3.4` |
| 内核 5.4（current） | 同上 | `orange-pi-5.4` |
| U-Boot 2020.04（current） | 同上 | `v2020.04` |

这意味着构建需要能访问 GitHub。如果网络访问 GitHub 困难（例如遇到 HTTP2/framing 错误），可使用 Release 页面提供的**离线源码包**作为备选：

- `linux-3.4.113-sun8i.tar.gz`（124 MB）—— 内核 3.4.113，commit `0a823f9d`
- `u-boot-2018.05-sun8i-linux3.4.tar.gz`（16 MB）—— U-Boot 2018.05，commit `7621a25`

这两个包是从上述 commit 直接导出的**原始未打补丁源码**，与构建脚本的自动补丁机制配套。

### 使用离线源码包

```bash
# 在仓库根目录
mkdir -p kernel/orange-pi-3.4-sun8i u-boot/v2018.05-sun8i-linux3.4

# 解压到构建脚本期望的目录
tar xzf linux-3.4.113-sun8i.tar.gz -C kernel/orange-pi-3.4-sun8i
tar xzf u-boot-2018.05-sun8i-linux3.4.tar.gz -C u-boot/v2018.05-sun8i-linux3.4

# 然后正常执行构建命令，脚本会检测源码已存在并自动应用 GCC11 补丁
```

注意：源码包是原始版本，**不要手动打补丁**。GCC11 兼容补丁已放在 `external/patch/kernel/sun8i-legacy/` 和 `external/patch/u-boot/u-boot-sun8i-legacy/`，构建时会自动应用。手动重复打补丁会导致冲突。

current 分支（5.4 内核）的源码拉取量较小且网络稳定性通常更好，如遇到问题可按同样方式从对应 commit 导出源码包。
