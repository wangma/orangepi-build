# Orange Pi 4 Pro（Allwinner A733）Ubuntu 22.04 server 镜像构建记录

本文档记录在 **Orange Pi 4 Pro 板子本机（aarch64）** 上，用本仓库 `next` 分支原生编译
`orangepi4pro` + `current`（Linux 6.6）+ `jammy`（Ubuntu 22.04 CLI）镜像的完整过程、
产物校验、与上游的差异以及踩坑记录。

## 1. 概要

| 项目 | 值 |
|------|-----|
| 目标板卡 | Orange Pi 4 Pro（Allwinner A733 / `sun60iw2`） |
| 镜像 | `Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img` |
| 发行版 | Ubuntu 22.04.5 LTS (jammy)，CLI（`BUILD_DESKTOP=no`，`cli_standard`） |
| 内核 | 6.6.98（分支 `orange-pi-6.6-sun60iw2`） |
| U-Boot | 官方随板载荷 1.0.6，重新打包为 1.1.0 deb（见第 6 节，**未重新编译**） |
| 镜像大小 | 3 527 409 664 字节（3.29 GiB） |
| SHA256（发布镜像） | `f1027e1842f017a2ed0c7c6e1357a57f2dd71fa04663d7357401e353bb15b3eb` |
| SHA256（构建刚完成时） | `ebd198c08aaefe6d7a43b5e1da1a979848bab06dfdc636077463082cd7dbbd21`（见 5.1） |
| 构建主机 | Orange Pi 4 Pro 本机，`Orange Pi 1.0.6 Jammy aarch64`，内核 5.15.147，8 核 / 11 GB RAM |
| 构建耗时 | 131 分钟（`[ o.k. ] Runtime [ 131 min ]`） |
| 构建日期 | 2026-12-11 晚 ~ 2026-12-12 05:00 UTC |

校验文件同时收录于本目录：`Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.sha`。

## 2. 环境要求

- **构建主机**：Orange Pi 4 Pro（aarch64），Ubuntu 22.04；8 核、≥8 GB RAM、≥20 GB 空闲磁盘
  （内核源码树 5.6 GB、镜像输出 3.3 GB，另需数 GB 中间产物）。
- **网络**：需要访问 `github.com`（内核源码、`orangepi-firmware` 等外部包）与
  `repo.huaweicloud.com`（jammy rootfs，经 `CHINA_DOWNLOAD_MIRROR=huawei`）。
- **权限**：构建必须 `sudo`（debootstrap、loop 设备、mount、写镜像）。
- **依赖**：由 `scripts/main.sh` → `prepare_host()` 自动安装。本机实际安装/升级的关键包包括
  `gcc-arm-linux-gnueabi`（sun60iw2 的 U-Boot 交叉编译器）、`gcc-arm-none-eabi`、`qemu-*`、
  `debootstrap`、`bison`/`flex`、`libssl-dev`、`device-tree-compiler`、`u-boot-tools` 等；
  `prepare_host` 同时把宿主 `systemd` 升级到 `249.11-0ubuntu3.23`（脚本标准行为，非本仓库改动）。
- **编译方式**：内核在 arm64 主机上是**原生编译**（日志 `Native compilation`），不使用 qemu；
  `sun60iw2` 仅 U-Boot 需要 `arm-linux-gnueabi-`（armhf），脚本会自动装好。

## 3. 一键构建

```bash
git clone git@github.com:wangma/orangepi-build.git
cd orangepi-build
git checkout next

# 一条命令：安装配置 + 准备 U-Boot deb + 构建镜像
sudo custom/scripts/build-orangepi4pro.sh
```

脚本做三件事（也可分开执行）：

1. 把 `custom/configs/config-orangepi4pro.conf` 安装到 `userpatches/`（该目录被 `.gitignore` 忽略，
   所以配置的**权威副本**放在 `custom/configs/`）；
2. 若 `output/debs/u-boot/linux-u-boot-current-orangepi4pro_1.1.0_arm64.deb` 不存在，调用
   `custom/scripts/make-uboot-deb.sh` 用本机已安装的官方 U-Boot 载荷重新打包（详见第 6 节）；
3. 执行 `sudo ./build.sh orangepi4pro`。

只做准备、不开始编译：

```bash
sudo custom/scripts/build-orangepi4pro.sh --prepare-only
```

等价的手工命令（便于查看/调整参数）：

```bash
sudo install -m 0644 custom/configs/config-orangepi4pro.conf userpatches/config-orangepi4pro.conf
sudo custom/scripts/make-uboot-deb.sh          # 仅首次需要
sudo ./build.sh orangepi4pro
```

构建配置要点：

| 变量 | 值 | 说明 |
|------|-----|------|
| `BOARD` / `BRANCH` / `RELEASE` | `orangepi4pro` / `current` / `jammy` | 6.6 内核 + Ubuntu 22.04 |
| `BUILD_OPT` | `image` | 完整镜像（不是仅 deb） |
| `KERNEL_CONFIGURE` | `no` | 使用 `external/config/kernel/linux-sun60iw2-current-a733.config` |
| `BUILD_DESKTOP` / `BUILD_MINIMAL` | `no` / `no` | CLI server（`cli_standard`） |
| `CLEAN_LEVEL` | 空 | **不要**加 `debs`，否则会删掉预置的 U-Boot deb（见第 7 节） |
| `COMPRESS_OUTPUTIMAGE` | `no` | 输出裸 `.img` + `.sha`；发布用 `.xz` 另行压缩 |
| `NO_APT_CACHER` | `yes` | 不安装 apt-cacher-ng |
| `DOWNLOAD_MIRROR` / `CHINA_DOWNLOAD_MIRROR` | `china` / `huawei` | rootfs 走华为云 ubuntu-ports |
| `GITEE_SERVER` | `no` | gitee 上 sun60iw2 内核仓库已失效（见第 7 节） |
| `EXTERNAL_NEW` / `USE_TORRENT` | `prebuilt` / `no` | 与上游默认一致 |

## 4. 产物与校验

```
output/images/Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98/
├── Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img        3 527 409 664 B
└── Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.sha
output/debs/
├── linux-image-current-sun60iw2_1.1.0_arm64.deb          10 746 048 B
├── linux-dtb-current-sun60iw2_1.1.0_arm64.deb               100 424 B
├── linux-headers-current-sun60iw2_1.1.0_arm64.deb        12 989 988 B
├── linux-image-current-sun60iw2-dbg_1.1.0_arm64.deb     116 649 624 B
├── jammy/orangepi-bsp-cli-orangepi4pro_1.1.0_arm64.deb      150 976 B
├── orangepi-config_1.1.0_all.deb                             46 028 B
├── orangepi-firmware_1.1.0_all.deb                       13 761 828 B
├── orangepi-plymouth-theme_1.1.0_all.deb                    106 780 B
├── orangepi-zsh_1.1.0_all.deb                             7 294 408 B
└── u-boot/linux-u-boot-current-orangepi4pro_1.1.0_arm64.deb  775 708 B
```

校验：

```bash
cd output/images/Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98
sha256sum -c Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.sha
# 或与仓库存档的 custom/docs/<同名>.img.sha 对比
```

> 自行重新构建时，`orangepi-build` 生成的 `.img.sha` 与你自己产物的哈希一致即可；
> 发布资产（`.img.xz`）请用 release 内的 `.img.xz.sha256` 校验，原因见 5.1。

烧录（写卡前务必确认设备名，别写到系统盘）：

```bash
lsblk
sudo dd if=Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img of=/dev/sdX \
        bs=4M status=progress conv=fsync && sync
```

首次登录：用户名 `orangepi`，密码 `orangepi`；`root` 密码同为 `orangepi`（`scripts/configuration.sh`）。
需要预置 WiFi/静态 IP 时，把 `/boot/orangepi_first_run.txt.template` 复制为
`/boot/orangepi_first_run.txt` 后填写。

## 5. 镜像结构实测（2026-12-12 校验）

```
$ file *.img
DOS/MBR boot sector; partition 1 : ID=0x83, startsector 65536, 6823936 sectors

$ fdisk -l *.img
Disk identifier: 0x0763aadc
Device  Boot  Start     End       Sectors   Size  Id  Type
....img1       65536   6889471   6823936   3.3G  83  Linux
```

- 前 32 MiB（扇区 0–65535）为 U-Boot 区域：偏移 8 KiB 处为 `be02 00ea 6547 4f4e 2e42 5430`
  （`eGON.BT0`）+ `{a2322351}` `dram1.0` —— 即 `write_uboot_platform()` 中
  `dd if=boot0_sdcard.fex of=$dev bs=8k seek=1`、`dd if=boot_package.fex of=$dev bs=8k seek=2050`
  的产物（`external/config/sources/families/include/sunxi64_common.inc:84`）。
- 唯一分区从 32 MiB 开始，`ext4`，整套系统在单分区内（`/boot` 也在这里），**无独立 boot 分区**。
- 挂载实测：
  - `/etc/os-release` → `PRETTY_NAME="Orange Pi 1.1.0 Jammy"`，`VERSION="22.04.5 LTS (Jammy Jellyfish)"`
  - `/etc/hostname` → `orangepi4pro`
  - `/etc/fstab` → `UUID=0f791836-5b23-466b-bd9a-0b4c14da3bde / ext4 defaults,noatime,commit=600,errors=remount-ro 0 1`
  - `/boot`：`boot.scr`、`boot.cmd`、`vmlinux-6.6.98-sun60iw2`（25 MB）、`uInitrd-6.6.98-sun60iw2`（13 MB）、
    `orangepiEnv.txt`、`orangepi_first_run.txt.template`、`dtb-6.6.98-sun60iw2/allwinner/`（46 个 dtb，
    含 `sun60i-a733-orangepi-4-pro.dtb`，与 `BOOT_FDT_FILE` 一致）
  - 用户：`root`、`orangepi`（uid 1000）
  - 已装包：`linux-image-current-sun60iw2`、`linux-dtb-current-sun60iw2`、`orangepi-bsp-cli-orangepi4pro`
  - 默认模块（`MODULES` in `external/config/boards/orangepi4pro.conf`）：`aic8800_fdrv aic8800_btlpm pvrsrvkm`

```bash
# 复现上面的检查（务必只读挂载：可写挂载会触发 ext4 日志重放，字节级哈希会变，见 5.1）
LOOP=$(sudo losetup -f --show -o $((65536*512)) Orangepi4pro_*.img)
sudo mount -o ro,noload $LOOP /mnt && cat /mnt/etc/os-release && ls /mnt/boot && sudo umount /mnt
sudo losetup -d $LOOP
```

### 5.1 关于两个 SHA256

| 哈希 | 含义 |
|------|------|
| `ebd198c0…bbd21` | 构建刚结束时 `orangepi-build` 生成的 `.img.sha`（镜像未被挂载过） |
| `f1027e18…5b3eb` | 当前发布的 `.img.xz` 解压后的字节流哈希（仓库 `custom/docs/*.img.sha` 记录的就是它） |

镜像在编写第 5 节时做过一次**可写挂载**（`mount` 未加 `-o ro`）用于读取 `/etc/os-release`、`/boot`
等文件。ext4 在挂载时会重放日志并更新超级块（mount count、最后挂载时间、orphan 清理等），
因此镜像文件在 2026-12-12 04:17 被内核写入了少量元数据，字节级哈希随之改变，**系统内容本身没有变化**
（文件系统仍可正常挂载、包列表/用户/内核不变）。

发布资产的一致性已按下面两条验证：`xz -t` 通过；解压流 `sha256sum` = `f1027e18…5b3eb`
= 当前 `.img` 的 `sha256sum`。校验发布文件时请用 release 里的 `.img.xz.sha256`：

```bash
sha256sum -c Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.xz.sha256   # f15f272e…399f44
xz -dc Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.xz | sha256sum   # f1027e18…5b3eb
```

## 6. 修改清单（相对上游 `next` @ 7f24222）

本分支**没有修改上游任何脚本/配置**（`git diff 7f24222 -- scripts external` 为空），本地实现全部以
新增文件的形式放在 `custom/` 下，便于随时 `git merge upstream/next`：

| 新增文件 | 作用 |
|----------|------|
| `custom/configs/config-orangepi4pro.conf` | 构建配置的权威副本（`build.sh` 需要它在 `userpatches/`，而该目录被忽略） |
| `custom/scripts/build-orangepi4pro.sh` | 一键构建入口（装配置 → 备 U-Boot deb → `./build.sh orangepi4pro`） |
| `custom/scripts/make-uboot-deb.sh` | 把本机官方 U-Boot 载荷重新打包成 `main.sh` 期望的 deb（原因见 6.1） |
| `custom/scripts/publish-release.sh` | 发布脚本：把 `.img.xz` / deb 包 / 校验文件 / 说明上传为 GitHub release asset |
| `custom/docs/OrangePi4Pro-jammy-6.6.98.md` | 本文档 |
| `custom/docs/Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.sha` | 镜像 SHA256 存档 |

### 6.1 为什么 U-Boot 不能在本机重新编译

`external/config/sources/families/sun60iw2.conf` 的 `uboot_custom_postprocess()` 有两个硬条件：

```bash
if [[ ${BRANCH} =~ legacy|current && $(dpkg --print-architecture) == amd64 ]]; then
        export PATH=${EXTER}/packages/pack-uboot/tools/:$PATH
        ...
        $EXTER/packages/pack-uboot/tools/dragonsecboot -pack boot_package.cfg
```

而 `external/packages/pack-uboot/tools/` 中的 `dtc`、`script`、`update_dtb`、`update_uboot`、
`dragonsecboot` 全部是 **ELF 64-bit LSB, x86-64** 可执行文件，在 A733 上无法运行。因此本地采取
“复用官方载荷”策略：

- 载荷来源：本机已安装包 `linux-u-boot-orangepi4pro-current 1.0.6`（文件日期 2025-11-26），
  位于 `/usr/lib/linux-u-boot-current-orangepi4pro_1.0.6_arm64/`（`boot0_sdcard.fex` 245 760 B、
  `boot_package.fex` 1 327 104 B、`boot0_spinor_a733.fex`、`boot_package_a733_nvme.fex`、
  `orangepi4pro-u-boot.dts`）以及共享的 `/usr/lib/u-boot/`（`LICENSE`、`platform_install.sh`、
  `sun60iw2p1_t736_defconfig`）。
- `custom/scripts/make-uboot-deb.sh` 按上游 deb 相同布局打包出
  `output/debs/u-boot/linux-u-boot-current-orangepi4pro_1.1.0_arm64.deb`
  （`Package: linux-u-boot-orangepi4pro-current`、`Version: 1.1.0`，版本号对齐
  `external/config/boards/orangepi4pro.conf` 的 `REVISION="1.1.0"`，只为让 `scripts/main.sh:584`
  的 `[[ ! -f ... ]]` 命中而跳过 `compile_uboot()`）。
- **注意**：镜像中的引导固件仍是官方 1.0.6 载荷；内核、DTB、BSP、rootfs 均为本次新构建。

## 7. 已知限制与踩坑记录

1. **U-Boot 未重新编译**（见 6.1）。要真正重编，需要一台 x86-64 主机执行 `compile_uboot()`，或为
   `pack-uboot/tools/` 提供 aarch64 版本的 `dragonsecboot`/`update_uboot`（上游未提供）。
2. **gitee 上游内核仓库失效**：`sun60iw2.conf` 中 `KERNELSOURCE` 只在 `GITEE_SERVER=yes` 时指向
   `gitee.com/orangepi-xunlong/orange-pi-6.6-sun60iw2.git`，该仓库现已返回 **HTTP 401**（不存在）。
   因此配置固定 `GITEE_SERVER="no"`，实际从
   `https://github.com/orangepi-xunlong/linux-orangepi.git` 的 `orange-pi-6.6-sun60iw2` 分支取源码。
3. **不要清 debs**：`CLEAN_LEVEL` 若包含 `debs`，会删除预置的 U-Boot deb，随后构建会尝试在 arm64 上
   打包 U-Boot 并失败（`uboot_custom_postprocess` 被跳过 → 等不到 deb）。
4. **首次构建没有 ccache 加速**：`USE_CCACHE` 默认开启，但缓存为空，首次仍是全量编译。
5. **构建时间**：本机 131 分钟，其中内核 6.6.98 全量编译（`-j12`）约 100 分钟，rootfs debootstrap +
   镜像组装约 30 分钟。
6. **验证范围**：镜像结构、分区、U-Boot 头部、`/boot` 内容、已装包、用户均已实测（第 5 节）；
   **未做真机写卡启动验证**（需额外 TF 卡/串口）。首次上板请优先观察 HDMI 与串口输出。
7. 日志噪声：`Failed to start nfs-server.service`、一次 `HTTP2 framing layer` git 重试，均可忽略。
8. **发布时 gh 老版本的草稿 release 坑**（Ubuntu jammy 只有 `gh 2.4.0`）：`gh release create` 建草稿后，
   它的 URL 会显示成 `releases/tag/untagged-xxxxxxxx`（这是 GitHub 对草稿的正常表现，不是 bug）；
   但 `GET /releases/tags/<tag>` **查不到草稿**，所以不能靠它拿 release id，要改用
   `GET /releases?per_page=100` 按 `tag_name` 匹配。`gh 2.4.0` 也没有 `gh release edit`，
   2.4.0 的 `gh release create` 也不支持 `--verify-tag` —— `publish-release.sh` 已按这些限制写成
   "建草稿 → `gh release upload --clobber` → `gh api -X PATCH` 转正" 的流程，
   中途中断只会留下草稿，重跑即可续传。

## 8. 从零复现步骤

```bash
# 1) 取仓库与发布线
git clone git@github.com:wangma/orangepi-build.git && cd orangepi-build
git checkout next

# 2) 一步构建（自动装依赖、拉源码、编内核、打 deb、debootstrap、组装镜像）
sudo custom/scripts/build-orangepi4pro.sh 2>&1 | tee /tmp/build-orangepi4pro.log

# 3) 校验产物
cd output/images/Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98
sha256sum -c Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.sha

# 4) 需要重复构建时（内核 deb 已存在会自动跳过编译）
cd ../../.. && sudo ./build.sh orangepi4pro
```

首次下载量参考（本机实测）：内核 git 仓库约 320 MB（fetch 后工作树约 5.6 GB，含构建产物）、
U-Boot 源码约 220 MB（本流程不编译 U-Boot，仅 fetch 拉取）、`external/cache/sources` 约 124 MB、
jammy rootfs 数百 MB 的 deb 包。

## 9. 源码来源（自包含说明）

| 组件 | 来源 | 分支/版本 |
|------|------|-----------|
| 内核 6.6 | `github.com/orangepi-xunlong/linux-orangepi.git` | `orange-pi-6.6-sun60iw2`（6.6.98） |
| U-Boot 载荷 | 本机官方包 `linux-u-boot-orangepi4pro-current 1.0.6` | `v2018.05-sun60iw2` 载荷（`sun60iw2p1_t736_defconfig`） |
| U-Boot 源码（本流程未使用） | `gitee.com/orangepi-xunlong/u-boot-orangepi.git` | `v2018.05-sun60iw2` |
| rootfs | `repo.huaweicloud.com/ubuntu-ports`（jammy） | Ubuntu 22.04.5 LTS |

`custom/scripts/*.sh` 中不含任何 `git clone`/`git pull` 构建脚本周边的拉取动作；内核源码由
`scripts/main.sh` 依据 `external/config/sources/families/sun60iw2.conf` 中的固定分支拉取（与上游行为
一致），U-Boot 完全不拉取/不编译，使用板载载荷。若需完全离线构建，可把内核源码树整体放在
`kernel/orange-pi-6.6-sun60iw2/`（本机构建后即为该状态，5.6 GB），构建时脚本会检测到已存在而跳过拉取。

## 10. Release

- Tag：`orangepi-build-orangepi4pro-jammy-20261212`（附注 tag，基于 `next`）
- Release 页面：<https://github.com/wangma/orangepi-build/releases/tag/orangepi-build-orangepi4pro-jammy-20261212>
- 资产：
  - `Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.xz`（镜像，小于 GitHub 单资产 2 GB 限制）
  - `Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.xz.sha256`
  - `orangepi4pro-jammy-6.6.98-debs.tar.gz` + `.sha256`（内核/DTB/headers/BSP/配置等 deb，便于免编译升级）
  - `RELEASE-NOTES.md`（构建日期、适用硬件、校验值）

发布/更新 release（需要 `repo` 权限的 PAT，或先 `gh auth login`）：

```bash
# 1) 准备资产（在构建机仓库根目录）
REL=output/releases/orangepi-build-orangepi4pro-jammy-20261212
tar -czf $REL/orangepi4pro-jammy-6.6.98-debs.tar.gz -C output/debs \
  linux-image-current-sun60iw2_1.1.0_arm64.deb linux-dtb-current-sun60iw2_1.1.0_arm64.deb \
  linux-headers-current-sun60iw2_1.1.0_arm64.deb jammy/orangepi-bsp-cli-orangepi4pro_1.1.0_arm64.deb \
  orangepi-config_1.1.0_all.deb orangepi-firmware_1.1.0_all.deb \
  orangepi-plymouth-theme_1.1.0_all.deb orangepi-zsh_1.1.0_all.deb \
  u-boot/linux-u-boot-current-orangepi4pro_1.1.0_arm64.deb
xz -T0 -6 -c output/images/Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98/Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img \
   > $REL/Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.xz
(cd $REL \
  && sha256sum Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.xz > Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.xz.sha256 \
  && sha256sum orangepi4pro-jammy-6.6.98-debs.tar.gz > orangepi4pro-jammy-6.6.98-debs.tar.gz.sha256)

# 2) 上传（脚本自动识别 gh CLI 或 GITHUB_TOKEN）
export GITHUB_TOKEN=ghp_xxx
custom/scripts/publish-release.sh
```

`custom/scripts/publish-release.sh` 会校验 tag 已推送到 `origin`，再创建（或补传）release 资产，
标题与正文取自 `RELEASE-NOTES.md`，不会把大文件提交进 Git。

### 10.1 发布结果（2026-12-12 实测）

| 项目 | 值 |
|------|-----|
| 发布方式 | `gh auth login`（设备码，gh 2.4.0）→ `custom/scripts/publish-release.sh` |
| 状态 | 已发布（非草稿、非预发布），GitHub 标记为 latest release |
| 上传耗时 | 约 4 分钟（646 MB `img.xz`，上行带宽决定） |
| 资产校验 | GitHub 侧计算的 `digest` 与本地一致：`img.xz` = `sha256:f15f272e…399f44`，`debs.tar.gz` = `sha256:cc7d8d58…e353b` |

**把 `img.xz` 解压后核对**：`f1027e18…5b3eb`（见 5.1）。校验 release 资产的官方方式是
`sha256sum -c <…>.img.xz.sha256`（下载的 `.sha256` 文件与仓库内生成的一致）。

上游 4 Pro 相关参考文件：`external/config/boards/orangepi4pro.conf`、
`external/config/sources/families/sun60iw2.conf`、
`external/config/kernel/linux-sun60iw2-current-a733.config`。
