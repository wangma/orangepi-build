# Windows 主机完整编译 Orange Pi One 镜像（WSL2 方案）

本目录属于 `custom/windows-x64-build` 分支，目标是在 Windows 10/11（x86_64）上通过 WSL2 + Ubuntu 22.04 完整编译 Orange Pi One 系统镜像。流程与 `custom/armhf-legacy-fixes` 分支类似，但主机是 WSL2 的 `amd64` 环境，因此不需要 arm64 主机补丁。

## 为什么用 WSL2

`orangepi-build` 依赖 `bash`、`apt`、`debootstrap`、`chroot`、loop 设备与 `sudo`，原生 Windows 无法直接运行。WSL2 提供完整 Linux 内核，且 `dpkg --print-architecture` 为 `amd64`；`scripts/compilation.sh` 原生允许 amd64 主机交叉编译 armhf，只需配合 `SKIP_EXTERNAL_TOOLCHAINS=yes` 使用 WSL 内的 `/usr/bin/arm-linux-gnueabihf-*`。

## 前置条件

- Windows 10 22H2 或 Windows 11，已启用 WSL2
- Ubuntu 22.04 LTS WSL 发行版（建议用户名 `orangepi`，且 `sudo` 免密）
- 磁盘剩余大于 30 GB（镜像约 3.3 GB，源码与缓存约 10 GB）
- 网络可访问 GitHub / Gitee（首次编译需下载内核 `orange-pi-5.4` 与 U-Boot `v2020.04` 源码）

## 快速开始

在 Windows PowerShell 中于仓库根目录执行：

```powershell
wsl --install -d Ubuntu-22.04
.\windows\build-orangepi-one.ps1 -RepoPath "F:\MyGithub\orangepi-build"
```

脚本默认使用第一个已安装的 WSL 发行版；如有多个发行版，可用 `-Distro Ubuntu-22.04` 显式指定。

脚本会：

1. 在 WSL 内安装交叉编译与 rootfs 工具；
2. 准备 `userpatches/config-default.conf` 软链接；
3. 以 `BOARD=orangepione BRANCH=current BUILD_OPT=image RELEASE=jammy BUILD_DESKTOP=yes DESKTOP_ENVIRONMENT=xfce ...` 执行完整镜像编译；
4. 将镜像与 SHA256 拷贝到 `-OutputDir`（默认 `<repo>\output\windows`）。

首次编译若需下载源码，追加 `-IgnoreUpdates no`。

## 关键参数

与 `custom/README.md` 中 Orange Pi One current 命令一致，额外强制：

- `SKIP_EXTERNAL_TOOLCHAINS=yes`：使用 WSL 内的系统交叉工具链
- `IGNORE_UPDATES=yes`：源码就绪后跳过网络更新；首次编译设为 `no`
- `UBOOT_COMPILER=arm-linux-gnueabihf-` / `KERNEL_COMPILER=arm-linux-gnueabihf-`

## 已知差异与注意事项

- 上游 `scripts/general.sh` 默认拒绝 WSL；本分支已打补丁 `windows/patches/allow-wsl2.patch`，并由构建脚本显式传入 `ALLOW_WSL2=yes`（同时设 `NO_HOST_RELEASE_CHECK=yes` 以兼容其他 Ubuntu WSL 版本）。
- Ubuntu 24.04 的 binutils 拒绝 Linux 5.4 汇编里的 `#alloc` 段标志；本分支在 `userpatches/kernel/sunxi-current/wsl2-binutils.patch` 中将其改为 `"a"`/`"ax"`，构建时自动应用。
- GCC 13 下 `drivers/ata/libahci.c` 的 `array_index_nospec(pmp, EM_MAX_SLOTS)` 会触发 `BUILD_BUG_ON`；本分支在 `userpatches/kernel/sunxi-current/wsl2-gcc13-libahci.patch` 中把第二个参数显式转为 `(int)`。
- WSL2 下 `systemd-detect-virt` 可能返回 `wsl`，构建脚本会跳过 git 自动更新，属正常。
- 若 rootfs 阶段出现 `exec format error`，在 WSL 内安装并启用 `binfmt-support qemu-user-static`。
- 构建脚本生成的 `.img.sha` 在写入 U-Boot 前计算；本分支在收集产物时用实际 `sha256sum` 重新生成。
- 不要设置 `CARD_DEVICE`，避免误写 Windows 磁盘。
- Windows 文件系统（`/mnt/c`、`/mnt/f`）性能较差，建议把源码放在 WSL 原生文件系统（如 `\\wsl$\Ubuntu-22.04\home\orangepi\orangepi-build`）以获得更快编译速度。

## 验证

```bash
cd <output-dir>
sha256sum -c Orangepione_3.0.8_ubuntu_jammy_desktop_xfce_linux5.4.65.img.sha
```
