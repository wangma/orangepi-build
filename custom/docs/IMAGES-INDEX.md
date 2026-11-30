# Orange Pi 内核与镜像编译 — 阶段性状态文档

> 文档生成日期：2026-11-25，最后更新：2026-11-29（补全 Orange Pi 5 Plus 镜像）
> 目的：仅凭本文档即可完整恢复当前编译环境的状态、复现所有产物、避免重复踩坑。
> 工作目录：`/home/orangepi/orangepi-build`
> 本机：Orange Pi 5 Plus（aarch64 / Ubuntu 22.04 jammy），所有编译均为**本机原生编译**，未烧录任何 TF 卡。

---

## 1. 项目背景与现状

源码是从 GitHub `https://github.com/orangepi-xunlong/orangepi-build.git` 下载的香橙派官方构建系统（源自 Armbian），之前系统挂掉后原封不动拷贝过来。当前分支 `next`，最新提交 `bdba421`。

### 关键结论

| 项目 | 状态 |
|---|---|
| 源码完整性 | 已修复拷贝导致的损坏（详见第 3 节） |
| 构建依赖 | 已全部安装（脚本自动 apt 完成） |
| 内核编译 | ✅ 成功（6.1.99-rockchip-rk3588、5.4.125-sun50iw9） |
| Orange Pi 5 完整镜像 | ✅ 成功（Ubuntu jammy server，2.3 GB） |
| Orange Pi 5 Plus 完整镜像 | ✅ 成功（Ubuntu jammy server，2.3 GB；见 `OrangePi5Plus/`） |
| Orange Pi Zero 3 桌面镜像 | ✅ 成功（Ubuntu jammy + XFCE，5.0 GB；见第 10 节） |
| Orange Pi One 桌面镜像（5.4） | ✅ 成功（Ubuntu jammy + XFCE，3.3 GB；见 `BASELINE-OrangePiOne.md`） |
| Orange Pi One 桌面镜像（legacy 3.4） | ✅ 成功（Ubuntu bionic + XFCE，2.3 GB；见 `OrangePiOne/Legacy3.4/`） |
| Orange Pi One 终端版（legacy 3.4） | ✅ 成功（Ubuntu bionic server，908 MB；见 `OrangePiOne/README.md`） |
| TF 卡烧录测试 | ✅ 已执行（2026-12-01），结果见第 11 节 |
| Orange Pi One 2.1.0 xenial 镜像（B 方案） | ✅ 编译成功（2.0 GB；见 `OrangePiOne/Legacy2.1.0Xenial/`） |

---

## 11. Orange Pi One 烧录测试记录（2026-12-01）

### 背景
用户反馈：之前编译的两个镜像烧录后均无法进入系统：
- `Orangepione_3.0.8_ubuntu_jammy_desktop_xfce_linux5.4.65.img`（5.4 内核 + jammy 桌面）—— 完全无法进入系统
- `Orangepione_3.0.8_ubuntu_bionic_desktop_xfce_linux3.4.113.img`（3.4 内核 + bionic 桌面）—— 可以进入系统，但仍有错误

参考基准：用户测试板子烧录官方 `Orangepione_2.1.0_ubuntu_xenial_desktop_linux3.4.113.7z` **可以正常启动**。

### 本轮测试

| 镜像 | 编译命令差异 | 烧录结果 |
|------|-------------|---------|
| `Orangepione_3.0.8_ubuntu_bionic_server_linux3.4.113.img` | `BUILD_DESKTOP=no`（终端版） | 可以加载内核，但仍然出错，修改意义不大 |

结论：3.0.8 代码基线（无论桌面/终端、jammy/bionic）均无法完全解决启动问题，切换到 **B 方案：2.1.0 xenial**。

### B 方案执行结果（2026-12-01）

- 代码基线：官方历史提交 `04ecc49`（REVISION=2.1.0，2020-12-21）
- 本地分支：`legacy-2.1.0-xenial`
- 产物：`OrangePiOne/Legacy2.1.0Xenial/Orangepione_2.1.0_ubuntu_xenial_desktop_linux3.4.113.img`（2.0 GB）
- SHA256：`107ad0db7db195cfcc8ee527a848a8a71245ba87c78237e847b449dc39882724`
- 编译耗时：30 分钟
- 必要修改：arm64 主机支持、工具链版本检测修复、GCC11 兼容补丁（已提交到分支）
- 状态：编译成功，镜像验证正确，**待烧录测试**

### 2.1.0 xenial 分支定位结果

官方仓库只有 `main` 和 `next` 分支，无 tag。通过 git 历史定位到：

| 提交 | 时间 | 说明 |
|------|------|------|
| `8d94f1b` | 2020-12-04 | REVISION 切到 2.1.0 |
| `04ecc49` | 2020-12-21 | 引入 H2/H3 legacy 3.4 支持，此时 REVISION=2.1.0 |
| `9178561` | 2021-03-30 | REVISION 切到 2.1.2 |

选定 `04ecc49` 作为 2.1.0 xenial 的代码基线：
- `orangepione.conf`：支持 `KERNEL_TARGET="legacy,current"`
- 完整的 xenial 桌面配置（PACKAGE_LIST_DESKTOP）
- 20 个 xenial desktop deb 包
- 工具链默认 `arm-none-linux-gnueabihf-`，需用 `UBOOT_COMPILER=arm-linux-gnueabihf-`、`KERNEL_COMPILER=arm-linux-gnueabihf-` 覆盖

### 两个板子的关系（重要）

Orange Pi 5（RK3588S）与 Orange Pi 5 Plus（RK3588）同属 `BOARDFAMILY=rockchip-rk3588`：

- **共用**：内核源码 `kernel/orange-pi-6.1-rk35xx/`、内核 defconfig `linux-rockchip-rk3588-current.config`、内核 `.deb` 包（按 family 命名，不按板名）。
- **不共用**：U-Boot defconfig（`orangepi_5_defconfig` vs `orangepi_5_plus_defconfig`）、设备树 DTB、U-Boot `.deb` 包（按板名命名）、镜像文件名（含板名）。
- 切换 `BOARD` 编译时，由于 `CLEAN_LEVEL="debs,oldcache"`，会清理同 family 的内核包再重建，因此**内核包会被互相覆盖**（内容实际相同，无影响）。

板级配置位于 `external/config/boards/orangepi5.conf` 和 `external/config/boards/orangepi5plus.conf`。

---

## 2. 环境信息

```
系统：Ubuntu 22.04.5 LTS (jammy)，aarch64
用户：orangepi（sudo 免密）
主机：Orange Pi 5 Plus（本机即目标架构，Native compilation）
磁盘：226G，剩余约 68G（2026-11-25）
项目大小：约 11G（含 4.8G 内核源码 + 2.6G 缓存 + 2G 输出）
```

编译脚本自动安装的依赖（部分）：`aptly, aria2, binfmt-support, ccache, cryptsetup, debootstrap, dwarves, gcc-arm-linux-gnueabihf, gcc-aarch64-linux-gnu, gcc-riscv64-linux-gnu, gcc-arm-none-eabi, qemu-user-static, systemd-container, uuid, gawk, libssl-dev, lzop, ccache, pixz` 等。

---

## 3. 发现的三个问题及修复（恢复状态的核心）

### 问题 1：`userpatches/config-default.conf` 符号链接丢失

拷贝时该软链接丢失，导致 `build.sh` 报 `Config file does not exist` 并退出。

**修复（已完成，无需再做）：**
```bash
cd /home/orangepi/orangepi-build
ln -sf config-example.conf userpatches/config-default.conf
```
验证：`ls -l userpatches/config-default.conf` 应显示指向 `config-example.conf`。

### 问题 2：内核源码 70 个文件丢失（大小写冲突）

Linux 内核源码中同时存在 `xt_DSCP.c`（大写，DSCP target）和 `xt_dscp.c`（小写，DSCP match）两个不同文件。拷贝时大小写被合并，大写版丢失，导致首次内核编译报：
```
make[3]: *** No rule to make target 'net/netfilter/xt_DSCP.o', needed by 'net/netfilter/modules.order'. Stop.
```

同类丢失的还有 `xt_HL.c`、`xt_MARK.c`、`xt_TCPMSS.c`、`xt_RATEEST.c`、各类 `*.h` 头文件和符号链接，共 **70 个**。

**修复（已完成）：**
```bash
cd /home/orangepi/orangepi-build/kernel/orange-pi-6.1-rk35xx
# 从 git 恢复所有丢失文件
git diff --name-only --diff-filter=D | while IFS= read -r f; do
  git show "HEAD:$f" > "$f" 2>/dev/null
done
# 修正被误写成普通文本文件的符号链接（55 个）
git ls-files -s | awk '$1=="120000" {print $4}' | while IFS= read -r f; do
  if [[ -e "$f" && ! -L "$f" ]]; then
    target=$(cat "$f"); rm -f "$f"; ln -s "$target" "$f"
  fi
done
```
验证：`git diff --name-only --diff-filter=D | wc -l` 应为 `0`；`ls -l scripts/dtc/include-prefixes/arm` 应显示符号链接。

### 问题 3：GitHub 网络不稳定

镜像编译期间 GitHub 多次出现 `curl 56 GnuTLS recv error`、`HTTP/2 stream not closed cleanly`、连接超时。Gitee 正常（约 2 秒响应）。

**解决方案（已实施）：**
1. 将 `u-boot` 仓库 remote 改为 Gitee：`https://gitee.com/orangepi-xunlong/u-boot-orangepi.git`
2. 从 Gitee 拉取 `rk35xx_packages`（rootfs 素材）并 checkout 到 `rk35xx_packages` 分支
3. 从 Gitee 拉取 `rkbin-tools` 分支（但版本过旧，见下）
4. 通过 ghproxy 单独下载 U-Boot 所需的新版 RK3588 固件（Gitee 分支没有这些版本）：
   ```bash
   cd /home/orangepi/orangepi-build/external/cache/sources/rkbin-tools/rk35
   sudo curl -fSL -o rk3588_bl31_v1.56.elf \
     "https://ghproxy.net/https://raw.githubusercontent.com/orangepi-xunlong/rk-rootfs-build/rkbin/rk35/rk3588_bl31_v1.56.elf"
   sudo curl -fSL -o rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.23.bin \
     "https://ghproxy.net/https://raw.githubusercontent.com/orangepi-xunlong/rk-rootfs-build/rkbin/rk35/rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.23.bin"
   ```
   这两个文件由 `external/config/sources/families/include/rockchip64_common.inc:65-66` 指定。
5. 最终使用 `IGNORE_UPDATES=yes` 参数跳过所有源码下载步骤，利用已缓存的源码完成编译。

**注意**：`kernel/orange-pi-6.1-rk35xx` 的 remote 保持 GitHub 原地址（Gitee 的 linux-orangepi 镜像返回 401 需认证），但源码已完整缓存，`IGNORE_UPDATES=yes` 时不会触发网络操作。

---

## 4. 编译命令速查（当前环境可直接复现）

所有命令均在 `/home/orangepi/orangepi-build` 下执行。

### 只编译内核（约 5 分钟，验证用）
```bash
sudo ./build.sh BOARD=orangepi5 BRANCH=current BUILD_OPT=kernel KERNEL_CONFIGURE=no IGNORE_UPDATES=yes
```

### 只编译 U-Boot
```bash
sudo ./build.sh BOARD=orangepi5 BRANCH=current BUILD_OPT=u-boot IGNORE_UPDATES=yes
```

### 编译完整 Ubuntu jammy server 镜像（本次实际使用，约 54 分钟）
```bash
sudo ./build.sh BOARD=orangepi5 BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=no IGNORE_UPDATES=yes
```

### 编译 Orange Pi 5 Plus 镜像（未执行，命令供后续使用）
```bash
sudo ./build.sh BOARD=orangepi5plus BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=no IGNORE_UPDATES=yes
```

### 编译 Orange Pi Zero 3 桌面镜像（已成功，约 9 分钟，缓存就绪时）
```bash
sudo ./build.sh BOARD=orangepizero3 BRANCH=current BUILD_OPT=image \
  RELEASE=jammy BUILD_DESKTOP=yes DESKTOP_ENVIRONMENT=xfce \
  DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base DESKTOP_APPGROUPS_SELECTED="" \
  IGNORE_UPDATES=yes
```
注意：首次需下载内核（1.4G）和 U-Boot（186M）源码，`IGNORE_UPDATES=yes` 仅在源码已缓存后使用。

### 参数说明
- `BOARD`：目标板型，配置在 `external/config/boards/*.conf`
- `BRANCH`：`current`（内核 6.1）或 `legacy`（内核 5.10）
- `BUILD_OPT`：`kernel` / `u-boot` / `rootfs` / `image`
- `RELEASE`：`jammy`(Ubuntu 22.04) / `bookworm`(Debian 12) / `bullseye` / `focal`
- `BUILD_DESKTOP=no`：server/minimal 版；`yes`：带桌面
- `IGNORE_UPDATES=yes`：**本机必须加**，否则会尝试访问 GitHub 导致失败
- `KERNEL_CONFIGURE=no`：跳过内核 menuconfig 交互

### 烧录触发防护
`scripts/debootstrap.sh` 中的烧录条件是 `[[ $(lsblk "$CARD_DEVICE") && -f ... ]]`。用户配置中 `CARD_DEVICE` 未设置（为空），因此**不会自动烧录**。若未来需要烧录，需显式设置 `CARD_DEVICE=/dev/sdX`。

---

## 5. 产物清单与位置

### 5.1 源码工作目录（原地，未移动）

| 内容 | 路径 |
|---|---|
| 构建系统 | `/home/orangepi/orangepi-build/` |
| 内核源码（已修复，rk3588） | `/home/orangepi/orangepi-build/kernel/orange-pi-6.1-rk35xx/` |
| 内核源码（Zero3，5.4） | `/home/orangepi/orangepi-build/kernel/orange-pi-5.4-sun50iw9/`（1.4G） |
| U-Boot 源码（rk3588） | `/home/orangepi/orangepi-build/u-boot/v2017.09-rk3588/` |
| U-Boot 源码（Zero3，h618） | `/home/orangepi/orangepi-build/u-boot/v2018.05-h618/`（186M） |
| 配置/补丁/BSP | `external/config/`、`external/patch/`、`external/packages/` |
| 源码缓存 | `external/cache/sources/`（含 rk35xx_packages、rkbin-tools 等） |
| 构建输出 | `output/debs/`、`output/images/` |
| 构建日志 | `output/debug/`（`output.log`、`compilation.log` 等） |
| 完整编译日志副本 | `/tmp/opi-image-build4.log`（镜像编译）、`/tmp/opi-kernel-build4.log`（内核编译） |

### 5.2 已归档到 `/home/orangepi/AI-Project/LinuxSystem/`

```
LinuxSystem/
├── README.md                          ← 本文档（总状态与恢复指南）
├── OrangePi5/
│   ├── README.md                      ← Orange Pi 5 专属说明
│   ├── Orangepi5_1.2.2_ubuntu_jammy_server_linux6.1.99.img   (2.3 GB)
│   ├── Orangepi5_1.2.2_ubuntu_jammy_server_linux6.1.99.img.sha
│   ├── linux-image-current-rockchip-rk3588_1.2.2_arm64.deb   (23 MB)
│   ├── linux-headers-current-rockchip-rk3588_1.2.2_arm64.deb  (13 MB)
│   ├── linux-dtb-current-rockchip-rk3588_1.2.2_arm64.deb      (99 KB)
│   └── linux-u-boot-current-orangepi5_1.2.2_arm64.deb         (587 KB)
├── OrangePi5Plus/
│   └── README.md                      ← Orange Pi 5 Plus 状态说明（无镜像）
└── OrangePiZero3/
    ├── README.md                      ← Orange Pi Zero 3 桌面版说明（含踩坑记录）
    ├── Orangepizero3_1.0.6_ubuntu_jammy_desktop_xfce_linux5.4.125.img  (5.0 GB)
    ├── Orangepizero3_1.0.6_ubuntu_jammy_desktop_xfce_linux5.4.125.img.sha
    ├── linux-image-current-sun50iw9_1.0.6_arm64.deb  (20 MB)
    ├── linux-dtb-current-sun50iw9_1.0.6_arm64.deb    (15 KB)
    ├── linux-u-boot-current-orangepizero3_1.0.6_arm64.deb  (595 KB)
    ├── orangepi-jammy-desktop-xfce_1.0.6_all.deb     (2.0 MB)
    └── orangepi-bsp-desktop-orangepizero3_1.0.6_arm64.deb (856 B)
```

### 5.3 Orange Pi 5 镜像详情

- 文件名：`Orangepi5_1.2.2_ubuntu_jammy_server_linux6.1.99.img`
- 大小：2,373,976,064 字节（2.3 GB）
- 格式：DOS/MBR 分区，单 ext4 根分区，U-Boot 已写入
- SHA256：`dc96cf2bc6fef1ec0d0d0d8bc99028d273c6333db2e49bb071898c24f4451e52`
- 内核：6.1.99-rockchip-rk3588，发行版 Ubuntu 22.04 jammy server（无桌面）
- 构建耗时：54 分钟
- 烧录方式（未执行）：`sudo dd if=<img> of=/dev/sdX bs=1M status=progress` 或用 balenaEtcher

---

## 6. Orange Pi 5 Plus 的状态说明

**当前没有 5 Plus 的完整镜像。** 原因与经过：

1. 最初成功编译过 5 Plus 的内核（命令 `BOARD=orangepi5plus BRANCH=current BUILD_OPT=kernel KERNEL_CONFIGURE=no`），产物为 4 个 `.deb`（image/headers/dtb/dbg，版本 1.2.2），日志见 `/tmp/opi-kernel-build4.log` 及 `output/debug/` 历史归档。
2. 后续编译 Orange Pi 5 镜像时，构建脚本的 `CLEAN_LEVEL="debs,oldcache"` 清理了 `rockchip-rk3588` family 的所有内核包，因此 5 Plus 的内核包已被覆盖/删除。
3. 由于两板共用 family，5 Plus 的内核包与 5 的**完全相同**（同源码、同 defconfig），所以 `OrangePi5/` 目录中的 `linux-image-current-rockchip-rk3588_1.2.2_arm64.deb` 对 5 Plus 同样适用。
4. 5 Plus 需要的是自己的 U-Boot 包（包名 `linux-u-boot-current-orangepi5plus_1.2.2_arm64.deb`），该包**未生成/未归档**。

**若未来需要 5 Plus 完整镜像**：执行第 4 节中的 5 Plus 命令即可，源码和固件已全部就绪，无需再处理网络问题。

**26-11-26测试烧录，可以进入系统，但是是服务器版的系统***

---

## 7. 源码备份评估

### 空间数据（2026-11-25）
- 整个 `orangepi-build` 项目：**11 GB**
  - 内核源码 `kernel/orange-pi-6.1-rk35xx/`：4.8 G（含 `.git` 与大量编译产物 `.o`）
  - U-Boot 源码：288 M
  - 缓存 `external/cache/`：2.6 G
  - 输出 `output/`：2.0 G
- 磁盘剩余：68 G（空间充足）

### 评估结论：**不建议整体复制 11 GB 做备份，建议做"最小可恢复备份"**

理由：
1. 源码可从 GitHub/Gitee 重新拉取，本文档第 3 节已记录所有修复步骤（大小写文件、符号链接、固件下载）。
2. 4.8 G 内核源码中大部分是 `.git` 对象和编译中间产物（`.o`），这些重新编译时会自动生成，备份价值低。
3. 真正需要保护的是"不可从网络轻易复原"的本地改动：
   - `userpatches/config-default.conf` 软链接
   - 已修复的内核源码中 70 个文件（若重新 clone 则天然完整，无需备份）
   - 手工下载的 2 个 RK3588 固件（可从 ghproxy 重新下载，但提前备份可省网络不稳定之苦）
   - `output/images/` 中的成品镜像（**已单独归档到 LinuxSystem**）

### 推荐的最小备份方案（可选，非必须）

若希望将来完全离线恢复，可打包以下内容（约 2.9 G，远小于 11 G）：

```bash
cd /home/orangepi/orangepi-build
tar czf /home/orangepi/AI-Project/LinuxSystem/orangepi-build-essential-backup.tar.gz \
  scripts/ \
  external/config/ \
  external/patch/ \
  external/packages/ \
  userpatches/ \
  external/cache/sources/rkbin-tools/rk35/rk3588_bl31_v1.56.elf \
  external/cache/sources/rkbin-tools/rk35/rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.23.bin
```

内核源码与 U-Boot 源码不打包（可从网络重新获取后按第 3 节修复）。成品镜像已独立归档，无需重复打包。

---

## 8. 恢复状态的标准流程（未来只加载本文档时）

1. 确认工作目录 `/home/orangepi/orangepi-build` 存在，git 分支为 `next`。
2. 检查 `userpatches/config-default.conf` 软链接存在（第 3 节问题 1）。
3. 检查内核源码 `git diff --name-only --diff-filter=D | wc -l` 为 0（第 3 节问题 2）。
4. 检查两个固件文件存在于 `external/cache/sources/rkbin-tools/rk35/`（第 3 节问题 3）。
5. 直接执行第 4 节对应命令，务必带 `IGNORE_UPDATES=yes`。
6. 产物在 `output/images/` 和 `output/debs/`，归档副本在 `/home/orangepi/AI-Project/LinuxSystem/`。

---

## 9. 重要提醒

- **不要**删除 `.codebuddy` 目录（项目相关数据）。
- git 状态中大量 `M`（mode change 100644→100755）只是拷贝时的权限变化，内容未变，按回车忽略即可。
- 本机是 aarch64，编译 arm64 是原生编译，速度远快于交叉编译。
- 全程**未烧录**任何 TF 卡；如需烧录请先确认 `CARD_DEVICE` 和目标设备名，避免写错盘。

---

## 10. Orange Pi Zero 3 桌面版编译记录（2026-11-26 新增）

### 结果
✅ 成功编译 Ubuntu 22.04 jammy + XFCE 桌面镜像，见 `OrangePiZero3/` 目录和该目录的 `README.md`。
- 镜像：`Orangepizero3_1.0.6_ubuntu_jammy_desktop_xfce_linux5.4.125.img`（5.0 GB）
- SHA256：`5b2068590eff5d45ad0ef9e6262f40aa63402d1a2592ab659893ecd9c059d68a`（已修正：构建脚本自动生成的 .sha 值不对，归档时用实际值覆盖）
- 已挂载镜像验证：`xfce4`/`xfce4-session`/`xfce4-panel` 等包状态均为 `install ok installed`，桌面确实存在。

### 与 rk3588 系列的关键差异
- `BOARDFAMILY=sun50iw9`（H618），架构 arm64，内核分支 `orange-pi-5.4-sun50iw9`（内核 5.4.125），U-Boot 分支 `v2018.05-h618`。
- 需要独立的内核源码 `kernel/orange-pi-5.4-sun50iw9/` 和 U-Boot 源码 `u-boot/v2018.05-h618/`，均通过 GitHub 下载（网络极慢，用 10 次自动重试脚本 `/tmp/zero3-download.sh` 才成功，详细过程见 `OrangePiZero3/README.md`）。
- 该 family **不支持从源码编译 U-Boot**，只从 `external/cache/debs/h618/` 复制预编译包。

### 三个关键踩坑（恢复时必须注意）

1. **桌面配置参数**：`DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base`（不是 `base`）。脚本搜索 `${DESKTOP_ENVIRONMENT_DIRPATH}/${DESKTOP_ENVIRONMENT_CONFIG_NAME}/packages`，实际目录是 `config_base`。设错会导致桌面包列表为空、桌面元包生成失败。
2. **后台无 TTY 必须设** `DESKTOP_APPGROUPS_SELECTED=""`，否则交互菜单卡住；不设会导致 `stty` 报错污染变量（日志出现 `-6: unknown option`）。
3. **U-Boot 预编译包版本**：板级 REVISION 是 1.0.6，但缓存只有 1.0.2。已将 1.0.2 包重打包为 1.0.6（改 control Version、内部目录名、`platform_install.sh` 的 DIR），产物在 `external/cache/debs/h618/linux-u-boot-current-orangepizero3_1.0.6_arm64.deb`，也已归档到 `OrangePiZero3/`。若清理缓存后重编，需重新制作此包。

### 编译日志
`/tmp/zero3-image-build4.log`（成功的最后一次编译）。

