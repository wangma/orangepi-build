#!/usr/bin/env bash
#
# build-orangepi4pro.sh - one-shot build of the Ubuntu 22.04 (jammy) CLI image
# for the Orange Pi 4 Pro (Allwinner A733 / sun60iw2), natively on an
# Orange Pi 4 Pro running Ubuntu 22.04.
#
# Steps
#   1. install the tracked build config into userpatches/ (gitignored)
#   2. make sure output/debs/u-boot/linux-u-boot-current-orangepi4pro_1.1.0_arm64.deb
#      exists, otherwise repackage the vendor payload (see make-uboot-deb.sh) so
#      that main.sh skips the amd64-only U-Boot packaging step
#   3. run ./build.sh orangepi4pro
#
# USAGE
#   sudo custom/scripts/build-orangepi4pro.sh                # full image build
#   sudo custom/scripts/build-orangepi4pro.sh --prepare-only  # config + u-boot deb only
#   sudo LOG=/tmp/build.log custom/scripts/build-orangepi4pro.sh
#
# OUTPUT
#   output/images/Orangepi4pro_<rev>_ubuntu_jammy_server_linux<kver>/
#       Orangepi4pro_<rev>_ubuntu_jammy_server_linux<kver>.img
#       Orangepi4pro_<rev>_ubuntu_jammy_server_linux<kver>.img.sha
#   output/debs/                      (kernel, dtb, headers, bsp-cli, ...)
#   output/debs/u-boot/               (repackaged vendor u-boot)
#
# RUNTIME on an 8-core A733 host: ~131 min for the full image (kernel 6.6.98).
#
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
BOARD=orangepi4pro
BRANCH=current
REVISION=${REVISION:-1.1.0}
ARCH=arm64

CONFIG_SRC=${REPO_ROOT}/custom/configs/config-orangepi4pro.conf
CONFIG_DST=${REPO_ROOT}/userpatches/config-orangepi4pro.conf
UBOOT_DEB=${REPO_ROOT}/output/debs/u-boot/linux-u-boot-${BRANCH}-${BOARD}_${REVISION}_${ARCH}.deb

PREPARE_ONLY=no
for arg in "$@"; do
	case ${arg} in
		--prepare-only) PREPARE_ONLY=yes ;;
		-h|--help) sed -n '2,30p' "${BASH_SOURCE[0]}"; exit 0 ;;
		*) echo "ERROR: unknown argument ${arg}" >&2; exit 2 ;;
	esac
done

die() { echo "ERROR: $*" >&2; exit 1; }

[[ ${EUID} -eq 0 ]] || die "must run as root: sudo ${BASH_SOURCE[0]}"

[[ -f ${CONFIG_SRC} ]] || die "${CONFIG_SRC} missing (broken checkout?)"

echo "==> [1/3] installing build config"
install -d "${REPO_ROOT}/userpatches"
install -m 0644 "${CONFIG_SRC}" "${CONFIG_DST}"
echo "    ${CONFIG_DST}"

echo "==> [2/3] ensuring prebuilt U-Boot deb"
if [[ -f ${UBOOT_DEB} ]]; then
	echo "    reusing ${UBOOT_DEB}"
else
	BOARD=${BOARD} BRANCH=${BRANCH} VERSION=${REVISION} ARCH=${ARCH} \
		"${REPO_ROOT}/custom/scripts/make-uboot-deb.sh"
fi
[[ -s ${UBOOT_DEB} ]] || die "U-Boot deb was not created: ${UBOOT_DEB}"

if [[ ${PREPARE_ONLY} == yes ]]; then
	echo "==> prepare-only: done (config + u-boot deb in place)"
	exit 0
fi

echo "==> [3/3] starting image build (this takes ~2h on the board itself)"
cd "${REPO_ROOT}"
exec ./build.sh "${BOARD}"
