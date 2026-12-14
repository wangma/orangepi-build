# wangma 本地实现（orangepi-build）

本仓库是 [`orangepi-xunlong/orangepi-build`](https://github.com/orangepi-xunlong/orangepi-build) 的 fork，
遵循 [`wangma/fork-playbook`](https://github.com/wangma/fork-playbook) 规则：**只依赖本仓库的代码、文档和
release 资产，就能复现构建并拿到可运行产物**。

- 上游：`orangepi-xunlong/orangepi-build`
- 权威发布线：`next` 分支（所有本地实现与 tag 都基于它）
- 历史定制分支（保留参考）：`custom/armhf-legacy-fixes`、`custom/windows-x64-build`、`legacy-2.1.0-xenial`
- 当前开发分支：`custom/orangepi5-jammy-xfce-6.1.99`（Orange Pi 5 jammy XFCE 桌面镜像配置）

## 已收录实现

| 目标 | 发行版/内核 | 构建入口 | 文档 | Release |
|------|-------------|----------|------|---------|
| Orange Pi 4 Pro（Allwinner A733 / `sun60iw2`） | Ubuntu 22.04 jammy + Linux 6.6.98 + 官方 U-Boot 载荷 | `sudo custom/scripts/build-orangepi4pro.sh` | [`custom/docs/OrangePi4Pro-jammy-6.6.98.md`](docs/OrangePi4Pro-jammy-6.6.98.md) | [`orangepi-build-orangepi4pro-jammy-20261212`](https://github.com/wangma/orangepi-build/releases/tag/orangepi-build-orangepi4pro-jammy-20261212) |
| Orange Pi 5（Rockchip RK3588S / `rockchip-rk3588`） | Ubuntu 22.04 jammy + Linux 6.1.99 + XFCE 桌面 | `sudo custom/scripts/build-orangepi5.sh` | —（配置就绪，待首次编译后补文档） | — |

### Orange Pi 4 Pro（A733）快速开始

```bash
git clone git@github.com:wangma/orangepi-build.git && cd orangepi-build
git checkout next
sudo custom/scripts/build-orangepi4pro.sh      # 一条命令出镜像（约 131 分钟）
```

产物：

```
output/images/Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98/
    Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img
    Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.sha
```

已发布镜像（无需自行编译）：`Orangepi4pro_1.1.0_ubuntu_jammy_server_linux6.6.98.img.xz`
及其 `.sha256`，见上方 Release 链接。资产校验值：

- `.img.xz` SHA256：`f15f272ec301f71978a27cb038cf5ac8b7e059339ed8d484c30de13c3d399f44`
- 解压后的 `.img` SHA256：`f1027e1842f017a2ed0c7c6e1357a57f2dd71fa04663d7357401e353bb15b3eb`
  （构建刚结束时为 `ebd198c08aaefe6d7a43b5e1da1a979848bab06dfdc636077463082cd7dbbd21`；
  差异来自验证时的可写挂载，详见文档 5.1）

要点：
- 在 **A733 板子本机（aarch64）** 上原生编译内核，不需要交叉工具链；
- 上游 `uboot_custom_postprocess()` 依赖 x86-64 工具，arm64 主机无法打包 U-Boot，
  因此复用板载官方 U-Boot 1.0.6 载荷（`custom/scripts/make-uboot-deb.sh` 重新打包成期望的 deb）；
- `CLEAN_LEVEL` **不能**包含 `debs`，否则会清掉上述 U-Boot deb。

### Orange Pi 5（RK3588S）快速开始（配置就绪，尚未编译）

分支：`custom/orangepi5-jammy-xfce-6.1.99`（基于 `next`）

```bash
git checkout custom/orangepi5-jammy-xfce-6.1.99
sudo custom/scripts/build-orangepi5.sh      # 安装配置 + sudo ./build.sh orangepi5
```

配置：`custom/configs/config-orangepi5.conf` —— `BOARD=orangepi5`、`BRANCH=current`
（`orange-pi-6.1-rk35xx`，当前内核 6.1.99）、`RELEASE=jammy`、`BUILD_DESKTOP=yes`、
`DESKTOP_ENVIRONMENT=xfce`、`DESKTOP_ENVIRONMENT_CONFIG_NAME=config_base`，
appgroups 与上游 `targets-desktop-beta.conf` 的桌面目标一致（全部 11 个）。

产物：

```
output/images/Orangepi5_1.2.4_ubuntu_jammy_desktop_xfce_linux6.1.99/
    Orangepi5_1.2.4_ubuntu_jammy_desktop_xfce_linux6.1.99.img
    Orangepi5_1.2.4_ubuntu_jammy_desktop_xfce_linux6.1.99.img.sha
```

镜像名来源：`Orangepi5`=BOARD、`1.2.4`=板级 `REVISION`、`ubuntu_jammy`=发行版与版本、
`desktop_xfce`=桌面镜像 + 桌面环境、`linux6.1.99`=`orange-pi-6.1-rk35xx` 分支内核版本。

要点：
- rk3588 的 U-Boot 打包在 arm64 主机上可用（`rockchip64_common.inc` 用 qemu-x86_64 跑 x86-64 工具），
  无需 Orange Pi 4 Pro 那样预置 U-Boot deb；
- 桌面环境的三个变量（`DESKTOP_ENVIRONMENT` / `DESKTOP_ENVIRONMENT_CONFIG_NAME` /
  `DESKTOP_APPGROUPS_SELECTED`）必须都显式设置，否则 `build.sh` 会停在 whiptail 菜单等待输入。

## 目录约定

```
custom/
├── README.md                    # 本文件：本地实现索引与发布说明
├── configs/                     # 构建配置的权威副本（userpatches/ 被 .gitignore 忽略）
├── scripts/                     # 一键构建入口、U-Boot 载荷重打包、发布脚本
└── docs/                        # 每个产物的构建记录、镜像结构实测、SHA256 存档
```

镜像本体（3–5 GB）不入库，只作为 release asset 发布；`custom/docs/*.img.sha` 用于核对自行编译的结果。

## 发布（release）

```bash
# 1) 构建产物 → xz + deb 包 + 校验文件（详见 custom/docs/... 第 10 节）
REL=output/releases/orangepi-build-orangepi4pro-jammy-20261212
# 2) 上传（需要 repo 权限的 PAT，或先 gh auth login）
export GITHUB_TOKEN=ghp_xxx
custom/scripts/publish-release.sh
```

`publish-release.sh` 会确认附注 tag 已推送到 `origin`，创建（或补传）release 资产，
正文取自同目录的 `RELEASE-NOTES.md`，符合 fork-playbook 的“产物 + 校验 + 说明”要求。

已按此流程发布成功（2026-12-12，`gh 2.4.0` 设备码登录）：release 为正式版并标记 latest，
GitHub 侧 `digest` 与本地 `sha256sum` 一致。两个注意点：

- **不要加 sudo**：`gh auth login` 的凭据在 `~/.config/gh/hosts.yml`，root 读不到；
  资产常见权限是 644，普通用户足够读。
- `gh 2.4.0`（Ubuntu jammy 自带）没有 `gh release edit`、`releases/tags/<tag>` 也查不到草稿，
  脚本已内置兼容处理（建草稿 → 上传 → `gh api` 转正），中途中断重跑即可续传。

## 与上游同步

```bash
git fetch origin                     # origin = git@github.com:wangma/orangepi-build.git
git checkout next
git merge origin/next                # 上游更新合入本地发布线（禁止 reset --hard 覆盖本地实现）
sudo custom/scripts/build-orangepi4pro.sh   # 合并后重新验证一键构建
```

## fork-playbook 自检

- [x] 从上游 fork，发布线明确为 `next`
- [x] 构建脚本中不含拉取上游**构建脚本仓库**的 `git clone` / `git pull`；内核源码按上游固定分支拉取
- [x] 构建所需配置、脚本、文档全部在本仓库内（`custom/`）
- [x] 有修改清单与踩坑记录文档（`custom/docs/OrangePi4Pro-jammy-6.6.98.md`）
- [x] 有一键构建入口（`custom/scripts/build-orangepi4pro.sh`）
- [x] 用附注 tag 发布：`orangepi-build-orangepi4pro-jammy-20261212`
- [x] release 含产物、`.sha256` 校验文件和 `RELEASE-NOTES.md`
- [x] 本 README 与文档中给出 release 链接
- [x] 已登记到 `wangma/fork-playbook` 的 `adopters.json`
