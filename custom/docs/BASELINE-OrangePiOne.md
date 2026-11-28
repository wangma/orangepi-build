# Orange Pi One 桌面镜像编译 — 基线文档

> 生成日期：2026-11-26
> 用途：你和朋友在同一基线上并行编译 Orange Pi One 桌面镜像。本文档只定义"编译前基线"，不含编译结果（结果将另写）。
> 当前状态：✅ 2026-11-27 已按此基线成功编译（见 `OrangePiOne/`）。本文档同时记录编译中发现的 4 个必要修正，朋友请按修正后的命令和前置条件操作。

---

## 0. 一句话基线

在一台 aarch64 主机（Ubuntu 22.04 jammy）上，使用 `orangepi-build` 提交 `bdba421`（`next` 分支），目标 `BOARD=orangepione`（**无横线**）、`BRANCH=current`（内核 5.4）、`RELEASE=jammy`、`BUILD_DESKTOP=yes`、`DESKTOP_ENVIRONMENT=xfce`，以 armhf 交叉编译方式构建完整桌面镜像。

---

## 1. 构建系统基线（必须一致）

| 项目 | 值 |
|---|---|
| 仓库 | `https://github.com/orangepi-xunlong/orangepi-build.git` |
| 分支 | `next`（远端 `origin/next`） |
| 提交 | `bdba421984211da19191dc6ac6818a247817335f` |
| 工作目录 | `/home/orangepi/orangepi-build` |
| 用户 | `orangepi`（sudo 免密） |
| 主机系统 | Ubuntu 22.04.5 LTS (jammy)，aarch64 |
| 主机 | Orange Pi 5 Plus（本机原生 aarch64，但目标 armhf 需交叉编译） |

### 关键文件指纹（md5，用于核对基线一致）

```
76502092361ce3dbd8e4cc23e620d01e  external/config/boards/orangepione.conf
2bede06ea377f7b6be45cfd21a7e03f0  external/config/sources/families/sun8i.conf
fe75d7807d73be6ed300df0216b752d1  external/config/sources/families/include/sunxi_common.inc
a375d7564ac230d2e80d7d0ae8d3529e  external/config/sources/armhf.conf
be8952fb1f13199c5298ef1fd63af6b6  scripts/compilation.sh
2c9720e6e2c6b5fcbffd6392b9af21f5  scripts/configuration.sh
064a99d9662d6d9b0eb0868b1178c969  scripts/desktop.sh
```

你和朋友可用以下命令核对：
```bash
cd /home/orangepi/orangepi-build
git rev-parse HEAD   # 应为 bdba4219842...
md5sum external/config/boards/orangepione.conf external/config/sources/families/sun8i.conf ...
```

### 已知的工作区状态（非内容修改）

- `git status` 有大量 `M`（mode change 100644→100755），是拷贝导致的文件权限变化，内容未变，可忽略。
- 根仓库 `origin` 已修正回 GitHub 官方地址（之前误改为 Gitee u-boot 地址）。
- `userpatches/config-default.conf` 必须存在并指向 `config-example.conf`：
  ```bash
  ln -sf config-example.conf userpatches/config-default.conf   # 若缺失
  ```

---

## 2. 目标板基线

| 项目 | 值 |
|---|---|
| BOARD | `orangepione`（**无横线**；`main.sh:233` 直接 source `config/boards/${BOARD}.conf`，配置文件是 `orangepione.conf`） |
| BOARD_NAME | Orange Pi One |
| SoC | Allwinner H3（四核 512MB） |
| BOARDFAMILY | `sun8i` |
| ARCH / ARCHITECTURE | `armhf` / `arm` (**32 位**) |
| KERNEL_IMAGE_TYPE | `zImage`（由 `configuration.sh:127` 最终设定，armhf 正确值） |
| BOOTCONFIG（U-Boot defconfig） | `orangepi_one_defconfig` |
| KERNEL_TARGET | `legacy,current` |

### 分支选择：current（5.4 内核）vs legacy（3.4 内核）

| | `current`（推荐） | `legacy` |
|---|---|---|
| 内核分支 | `orange-pi-5.4` | `orange-pi-3.4-sun8i` |
| LINUXFAMILY | `sunxi` | `sun8i` |
| 内核 defconfig | `linux-sunxi-current.config`（5.4.65） | `linux-sun8i-legacy.config` |
| U-Boot 分支 | `v2020.04`（默认）或 `v2018.05-sun8i-linux3.4` | `v2018.05-sun8i-linux3.4` |
| KERNEL_COMPILER | `arm-none-linux-gnueabihf-`（默认） | `arm-linux-gnueabihf-` |
| 桌面支持 | jammy xfce `support=supported` | 3.4 内核较老，不推荐桌面 |

**基线选择 `BRANCH=current`（内核 5.4）**，理由：内核较新、桌面支持明确、与 jammy 兼容更好。

---

## 3. 源码基线（编译前必须准备）

Orange Pi One 使用 armhf 架构，与之前已缓存的 rk3588/sun50iw9（arm64）完全不同，需要**单独下载**以下源码：

| 源码 | 分支 | 目标目录 | 大小估计 | GitHub 可用性 |
|---|---|---|---|---|
| 内核 | `orange-pi-5.4` | `kernel/orange-pi-5.4/` | ~1.4 GB | ✅ API 200 |
| U-Boot | `v2020.04` | `u-boot/v2020.04/` | ~200 MB | ✅ API 200 |

仓库地址：
- 内核：`https://github.com/orangepi-xunlong/linux-orangepi.git`
- U-Boot：`https://github.com/orangepi-xunlong/u-boot-orangepi.git`

### ⚠️ 网络风险（最重要的基线约束）

本机 GitHub 连接不稳定（TLS 中断、超时、约 20-70KB/s）。Zero3 源码（1.6GB）用了约 1 小时 + 10 次重试才下载成功。**朋友那边如果网络好，可以先下载好源码再同步**，这是最高效的协作方式。

推荐的下载脚本（带重试，可直接使用）：
```bash
cat > /tmp/download-one.sh << 'EOF'
#!/bin/bash
retry() {
  local url=$1 dir=$2 branch=$3 name=$4
  for i in $(seq 1 15); do
    echo "[$(date +%H:%M:%S)] 尝试 $i: $name"
    sudo rm -rf "$dir"
    sudo git clone --depth 1 --branch "$branch" --single-branch "$url" "$dir" 2>&1 | tail -2
    if sudo git -C "$dir" rev-parse HEAD >/dev/null 2>&1; then
      echo "SUCCESS $name HEAD=$(sudo git -C "$dir" rev-parse --short HEAD)"
      return 0
    fi
    sleep 10
  done
  echo "FAILED $name"; return 1
}
cd /home/orangepi/orangepi-build
retry https://github.com/orangepi-xunlong/linux-orangepi.git kernel/orange-pi-5.4 orange-pi-5.4 kernel-5.4
retry https://github.com/orangepi-xunlong/u-boot-orangepi.git u-boot/v2020.04 v2020.04 uboot-v2020.04
EOF
bash /tmp/download-one.sh
```

下载成功后记录 commit（双方需核对）：
```bash
sudo git -C kernel/orange-pi-5.4 rev-parse HEAD
sudo git -C u-boot/v2020.04 rev-parse HEAD
```
本机已完成下载（2026-11-26）：内核 commit `018b9c0bc`，U-Boot commit `c97dbbca`。朋友需核对一致。

---

## 4. 工具链与环境基线

| 项目 | 状态 |
|---|---|
| `arm-linux-gnueabihf-gcc` | ✅ 11.4.0（`/usr/bin/arm-linux-gnueabihf-gcc`） |
| `libc6-dev-armhf-cross` | ✅ 2.35-0ubuntu1cross3 |
| `qemu-arm-static` | ✅ `/usr/bin/qemu-arm-static`（4.5MB） |
| `/proc/sys/fs/binfmt_misc` | ❌ **目录不存在**（之前日志报 `mount: binfmt_misc: mount point does not exist`） |
| 磁盘剩余 | 54 GB（项目已 19G，armhf 源码再加约 1.6G 后仍有空间） |

### binfmt_misc 缺失的影响与对策

构建系统用 `qemu-arm-static` 作为 chroot 中 armhf 二进制的模拟方案（`armhf.conf:10` 设 `QEMU_BINARY=qemu-arm-static`）。binfmt_misc 不存在不一定致命，但**这是本机首次编译 armhf 镜像的最大未知数**。若 rootfs 阶段报 `exec format error` 或 chroot 失败，需要手动加载 binfmt_misc 内核模块：
```bash
sudo modprobe binfmt_misc
sudo mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc
```
（若内核不支持模块，则只能依赖 qemu-arm-static 的 chroot 调用路径。）

---

## 5. 编译参数基线（双方必须完全一致）

```bash
cd /home/orangepi/orangepi-build
sudo ./build.sh BOARD=orangepione BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=yes DESKTOP_ENVIRONMENT=xfce \
  DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base DESKTOP_APPGROUPS_SELECTED="" \
  UBOOT_COMPILER=arm-linux-gnueabihf- KERNEL_COMPILER=arm-linux-gnueabihf- \
  SKIP_EXTERNAL_TOOLCHAINS=yes IGNORE_UPDATES=yes
```

**编译前必做（否则会失败，详见第 10 节）**：
```bash
# 1. 应用 arm64 主机交叉编译补丁
cd /home/orangepi/orangepi-build
patch -p1 < /home/orangepi/AI-Project/LinuxSystem/arm64-cross-compile-armhf.patch
# 2. 关闭 ac200 驱动（GCC 11 兼容）
sudo sed -i 's/^CONFIG_AC200_PHY=m/# CONFIG_AC200_PHY is not set/' external/config/kernel/linux-sunxi-current.config
```

### 参数逐项说明（踩坑点）

| 参数 | 为什么这样设 |
|---|---|
| `BOARD=orangepione` | 板级配置文件是 `orangepione.conf`，`main.sh` 直接 source `config/boards/${BOARD}.conf`，所以必须无横线 |
| `BRANCH=current` | 内核 5.4，桌面支持更好 |
| `BUILD_OPT=image` | 完整镜像（不是只编内核） |
| `RELEASE=jammy` | Ubuntu 22.04 |
| `BUILD_DESKTOP=yes` | 桌面版 |
| `DESKTOP_ENVIRONMENT=xfce` | 轻量桌面，适合 512MB RAM |
| `DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base` | **必须完整目录名**，用 `base` 会导致桌面包列表为空（Zero3 踩过坑） |
| `DESKTOP_APPGROUPS_SELECTED=""` | **必须显式设空**，避免无 TTY 时交互菜单卡住/变量污染 |
| `IGNORE_UPDATES=yes` | 跳过 GitHub 下载（源码准备好后）；若源码未就绪，先去掉此项下载 |
| `UBOOT_COMPILER=arm-linux-gnueabihf-` / `KERNEL_COMPILER=arm-linux-gnueabihf-` | **必须显式覆盖**。`armhf.conf` 默认用 `arm-none-linux-gnueabihf-`（Armbian 定制工具链，本机未安装），会报 `ccache: Could not find compiler "arm-none-linux-gnueabihf-gcc"`。本机只有 Ubuntu 官方的 `arm-linux-gnueabihf-gcc` 11.4.0（legacy 分支用的就是它，兼容） |

### 烧录防护
用户配置 `CARD_DEVICE` 未设置，`scripts/debootstrap.sh` 的烧录条件 `[[ $(lsblk "$CARD_DEVICE") && -f ... ]]` 不成立，**不会自动烧录**。

---

## 6. 预期产物基线

编译成功后，镜像应生成在：
```
/home/orangepi/orangepi-build/output/images/Orangepione_<REVISION>_ubuntu_jammy_desktop_xfce_linux5.4.65/
```
命名规则：`${BOARD^}_${REVISION}_${DISTRIBUTION}_${RELEASE}_${IMAGE_TYPE}_${DESKTOP_ENVIRONMENT}_linux<内核版本>`，即 `Orangepione` 开头（`BOARD=orangepione` 首字母大写）。`orangepione.conf` 未显式定义 REVISION，实际版本以编译输出为准。

预期镜像内含：
- Ubuntu 22.04 jammy + XFCE 桌面
- 内核 5.4.65（armhf/zImage）
- U-Boot（写入镜像起始扇区）

**编译完成后需双方核对**：镜像文件名、大小、SHA256、`xfce4-session` 等包是否安装。

---

## 7. 与之前编译的差异总结（供朋友参考）

| | Orange Pi 5 / 5 Plus（已完成） | Zero 3（已完成） | **One（本次）** |
|---|---|---|---|
| 架构 | arm64 | arm64 | **armhf（32位）** |
| 编译方式 | 原生 | 原生 | **交叉编译** |
| 内核源码 | 已缓存 6.1-rk35xx | 已缓存 5.4-sun50iw9 | **需下载 5.4（~1.4G）** |
| U-Boot 源码 | 已缓存 | 已缓存 | **需下载 v2020.04（~200M）** |
| U-Boot 编译 | 源码编译 | 只复制预编译包 | **源码编译**（sun8i 不在复制例外中） |
| binfmt | 不需要 | 不需要 | **可能需要**（qemu-arm-static 已装） |
| rootfs 缓存 | jammy-cli-arm64 已缓存 | jammy-xfce-arm64 已缓存 | **jammy-armhf 无缓存，需全新建** |

---

## 8. 基线确认清单（编译前逐项打勾）

- [ ] `git rev-parse HEAD` = `bdba4219842...`
- [ ] `userpatches/config-default.conf` 软链接存在
- [x] 内核源码 `kernel/orange-pi-5.4/` 已下载，commit `018b9c0bc`
- [x] U-Boot 源码 `u-boot/v2020.04/` 已下载，commit `c97dbbca`
- [ ] `arm-linux-gnueabihf-gcc --version` = 11.4.0
- [ ] `qemu-arm-static` 存在
- [ ] 了解 binfmt_misc 缺失的应对方案
- [ ] 磁盘剩余 > 20 GB
- [ ] 双方确认编译命令第 5 节完全一致

---

## 9. 状态记录

- 2026-11-26：基线整理完成。
- 2026-11-26：源码下载完成（内核 `018b9c0bc`、U-Boot `c97dbbca`），开始编译。
- 2026-11-27：编译成功，镜像已归档到 `OrangePiOne/`，耗时 52 分钟。

## 10. 编译中发现的 4 个必要修正（朋友必须照做）

这四个问题是本机 arm64 主机编 armhf 目标时特有的，官方基线不会遇到。

### 修正 1：工具链名称
`armhf.conf` 默认用 `arm-none-linux-gnueabihf-`（Armbian 定制工具链，本机未安装）。必须用命令行参数覆盖为 Ubuntu 官方的 `arm-linux-gnueabihf-`（已在第 5 节命令中）。

### 修正 2：arm64 主机交叉编译补丁（关键）
`scripts/compilation.sh:422` 的架构判断只允许「原生编译」或「amd64 主机交叉编译」，arm64 主机编 armhf 会报 `Architecture [armhf] is not supported`。
补丁已归档为 `arm64-cross-compile-armhf.patch`，应用方法见第 5 节。补丁内容：把架构判断扩展为 arm64 也走交叉编译分支，并在找不到外部工具链时回退到 `/usr/bin`。需配合 `SKIP_EXTERNAL_TOOLCHAINS=yes`。

### 修正 3：关闭 ac200 驱动（GCC 11 兼容）
Linux 5.4 源码 `include/linux/mfd/ac200.h` 中 `ac200_reg_write`/`ac200_reg_mod` 声明被注释（`//int ...`），GCC 11 编译 `drivers/net/phy/ac200.c` 时报 `implicit-function-declaration` 错误（且 `-Werror`）。
解决：在 defconfig 中关闭该驱动：
```bash
sudo sed -i 's/^CONFIG_AC200_PHY=m/# CONFIG_AC200_PHY is not set/' external/config/kernel/linux-sunxi-current.config
```
修复后的配置备份为 `orangepione-kernel-config-fixed.config`。

### 修正 4：SHA256 时机
构建脚本在计算 SHA 后才写入 U-Boot，导致 `.img.sha` 与实际镜像内容不符。归档时用实际 sha256sum 值覆盖了 `.sha` 文件（已验证 `sha256sum -c` 通过）。

### 最终验证结果
- 镜像：`Orangepione_3.0.8_ubuntu_jammy_desktop_xfce_linux5.4.65.img`（3.3 GB）
- SHA256：`c96d25df419b037dd19dc7f30111b65b0538f7c9a913274666e11684ae9e236b`
- 挂载验证：12 个 xfce 包已安装，`xfce4-session` 状态正常，`startxfce4` 存在
- 完整日志：`/tmp/one-image-build4.log`
