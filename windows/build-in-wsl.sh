#!/usr/bin/env bash
# 在 WSL2 Ubuntu 22.04 内完整编译 Orange Pi One 镜像。
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

BOARD="${BOARD:-orangepione}"
BRANCH="${BRANCH:-current}"
BUILD_OPT="${BUILD_OPT:-image}"
RELEASE="${RELEASE:-jammy}"
BUILD_DESKTOP="${BUILD_DESKTOP:-yes}"
DESKTOP_ENVIRONMENT="${DESKTOP_ENVIRONMENT:-xfce}"
DESKTOP_ENVIRONMENT_CONFIG_NAME="${DESKTOP_ENVIRONMENT_CONFIG_NAME:-config_base}"
DESKTOP_APPGROUPS_SELECTED="${DESKTOP_APPGROUPS_SELECTED:-}"
UBOOT_COMPILER="${UBOOT_COMPILER:-arm-linux-gnueabihf-}"
KERNEL_COMPILER="${KERNEL_COMPILER:-arm-linux-gnueabihf-}"
SKIP_EXTERNAL_TOOLCHAINS="${SKIP_EXTERNAL_TOOLCHAINS:-yes}"
IGNORE_UPDATES="${IGNORE_UPDATES:-yes}"
OUTPUT_DIR="${OUTPUT_DIR:-${SRC}/output/windows}"

export DEBIAN_FRONTEND=noninteractive

echo "[windows] repo: ${SRC}"
echo "[windows] board=${BOARD} branch=${BRANCH} release=${RELEASE} desktop=${BUILD_DESKTOP}"

# 1. 安装 WSL 侧依赖（重复执行安全）
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
	build-essential \
	gcc-arm-linux-gnueabihf libc6-dev-armhf-cross \
	qemu-user-static binfmt-support \
	debootstrap gawk ccache pixz uuid-runtime

# 2. 准备默认配置软链接
mkdir -p "${SRC}/userpatches"
if [[ ! -e "${SRC}/userpatches/config-default.conf" ]]; then
	ln -sf config-example.conf "${SRC}/userpatches/config-default.conf"
fi

# 3. 完整编译镜像
cd "${SRC}"
sudo env \
	SKIP_EXTERNAL_TOOLCHAINS="${SKIP_EXTERNAL_TOOLCHAINS}" \
	IGNORE_UPDATES="${IGNORE_UPDATES}" \
	ALLOW_WSL2=yes \
	NO_HOST_RELEASE_CHECK=yes \
	./build.sh \
	BOARD="${BOARD}" BRANCH="${BRANCH}" BUILD_OPT="${BUILD_OPT}" \
	RELEASE="${RELEASE}" BUILD_DESKTOP="${BUILD_DESKTOP}" \
	DESKTOP_ENVIRONMENT="${DESKTOP_ENVIRONMENT}" \
	DESKTOP_ENVIRONMENT_CONFIG_NAME="${DESKTOP_ENVIRONMENT_CONFIG_NAME}" \
	DESKTOP_APPGROUPS_SELECTED="${DESKTOP_APPGROUPS_SELECTED}" \
	UBOOT_COMPILER="${UBOOT_COMPILER}" KERNEL_COMPILER="${KERNEL_COMPILER}"

# 4. 收集产物并生成正确 SHA256
mkdir -p "${OUTPUT_DIR}"
BOARD_CAP="$(echo "${BOARD:0:1}" | tr '[:lower:]' '[:upper:]')${BOARD:1}"
IMG_DIR="$(find "${SRC}/output/images" -maxdepth 1 -type d -name "${BOARD_CAP}_*" | sort | tail -1)"
[[ -n "${IMG_DIR}" ]] || { echo "未找到镜像输出目录" >&2; exit 1; }

IMG="$(find "${IMG_DIR}" -maxdepth 1 -type f -name '*.img' | head -1)"
[[ -n "${IMG}" ]] || { echo "未找到 .img 文件" >&2; exit 1; }

IMG_NAME="$(basename "${IMG}")"
cp -f "${IMG}" "${OUTPUT_DIR}/${IMG_NAME}"
(
	cd "${OUTPUT_DIR}"
	sha256sum "${IMG_NAME}" > "${IMG_NAME}.sha"
)

echo "[windows] 镜像已输出到: ${OUTPUT_DIR}/${IMG_NAME}"
echo "[windows] 校验文件: ${OUTPUT_DIR}/${IMG_NAME}.sha"
