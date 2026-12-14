#!/usr/bin/env bash
#
# build-orangepi5.sh - one-shot build of the Ubuntu 22.04 (jammy) XFCE desktop
# image for the Orange Pi 5 (Rockchip RK3588S / rockchip-rk3588), kernel
# branch "current" (Linux 6.1).
#
# Steps
#   1. install the tracked build config into userpatches/ (gitignored)
#   2. run ./build.sh orangepi5
#
# USAGE
#   sudo custom/scripts/build-orangepi5.sh                # full image build
#   sudo custom/scripts/build-orangepi5.sh --prepare-only  # install config only
#   sudo LOG=/tmp/build.log custom/scripts/build-orangepi5.sh
#
# OUTPUT
#   output/images/Orangepi5_1.2.4_ubuntu_jammy_desktop_xfce_linux6.1.99/
#       Orangepi5_1.2.4_ubuntu_jammy_desktop_xfce_linux6.1.99.img
#       Orangepi5_1.2.4_ubuntu_jammy_desktop_xfce_linux6.1.99.img.sha
#   output/debs/                      (kernel, dtb, headers, bsp-cli, u-boot, ...)
#
# NOTES
#   - Unlike sun60iw2/Orange Pi 4 Pro, the rk3588 U-Boot packaging has native
#     support for aarch64 hosts (rockchip64_common.inc runs the x86-64 rockchip
#     tools through qemu-x86_64), so no prebuilt U-Boot deb is needed.
#   - Builds natively on an arm64 host; must run as root.
#
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
BOARD=orangepi5

CONFIG_SRC=${REPO_ROOT}/custom/configs/config-orangepi5.conf
CONFIG_DST=${REPO_ROOT}/userpatches/config-orangepi5.conf

PREPARE_ONLY=no
for arg in "$@"; do
	case ${arg} in
		--prepare-only) PREPARE_ONLY=yes ;;
		-h|--help) sed -n '2,31p' "${BASH_SOURCE[0]}"; exit 0 ;;
		*) echo "ERROR: unknown argument ${arg}" >&2; exit 2 ;;
	esac
done

die() { echo "ERROR: $*" >&2; exit 1; }

[[ ${EUID} -eq 0 ]] || die "must run as root: sudo ${BASH_SOURCE[0]}"

[[ -f ${CONFIG_SRC} ]] || die "${CONFIG_SRC} missing (broken checkout?)"

echo "==> [1/2] installing build config"
install -d "${REPO_ROOT}/userpatches"
install -m 0644 "${CONFIG_SRC}" "${CONFIG_DST}"
echo "    ${CONFIG_DST}"

if [[ ${PREPARE_ONLY} == yes ]]; then
	echo "==> prepare-only: done (config in place)"
	exit 0
fi

echo "==> [2/2] starting image build (orangepi5 / current / jammy / xfce)"
cd "${REPO_ROOT}"
exec ./build.sh "${BOARD}"
