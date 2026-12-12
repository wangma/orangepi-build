#!/usr/bin/env bash
#
# make-uboot-deb.sh - repackage the vendor U-Boot payload of the Orange Pi 4 Pro
# into the .deb that orangepi-build's main.sh expects, so that a build running on
# an aarch64 host can skip U-Boot compilation.
#
# WHY THIS EXISTS
#   external/config/sources/families/sun60iw2.conf :: uboot_custom_postprocess()
#   is guarded by
#       [[ ${BRANCH} =~ legacy|current && $(dpkg --print-architecture) == amd64 ]]
#   and it needs the prebuilt x86-64 binaries shipped in
#       external/packages/pack-uboot/tools/   (dtc, script, update_dtb,
#       update_uboot, dragonsecboot - all ELF 64-bit x86-64)
#   Neither of those can run on the A733 board itself, so U-Boot cannot be
#   compiled/packaged locally. scripts/main.sh:584 only calls compile_uboot()
#   when output/debs/u-boot/linux-u-boot-<branch>-<board>_<REVISION>_<arch>.deb
#   is missing; providing it makes the build reuse the payload that the board's
#   own vendor image already installed under /usr/lib/.
#
# WHAT IT PRODUCES (same layout as an upstream-built u-boot deb)
#   /usr/lib/linux-u-boot-<branch>-<board>_<version>_<arch>/
#       boot0_sdcard.fex  boot_package.fex  boot0_spinor_a733.fex
#       boot_package_a733_nvme.fex  orangepi4pro-u-boot.dts
#   /usr/lib/u-boot/
#       LICENSE  platform_install.sh  sun60iw2p1_t736_defconfig
#   DEBIAN/control  (Package: linux-u-boot-<board>-<branch>, Version: <version>)
#
# PAYLOAD PROVENANCE
#   The payload inside that .deb is the vendor U-Boot that shipped with the
#   Orange Pi 4 Pro image (linux-u-boot-orangepi4pro-current 1.0.6, files dated
#   2025-11-26). It is repackaged as-is; the deb version string is set to the
#   repository REVISION only so that main.sh recognises it. This release
#   therefore does NOT contain a freshly compiled U-Boot - see
#   custom/docs/OrangePi4Pro-jammy-6.6.98.md for details.
#
# USAGE
#   sudo custom/scripts/make-uboot-deb.sh                # auto-detect vendor payload
#   sudo VERSION=1.1.0 BRANCH=current custom/scripts/make-uboot-deb.sh
#   sudo VENDOR_DIR=/path/to/payload custom/scripts/make-uboot-deb.sh
#
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
BOARD=${BOARD:-orangepi4pro}
BRANCH=${BRANCH:-current}
VERSION=${VERSION:-1.1.0}          # must equal REVISION used by the build
ARCH=${ARCH:-arm64}
MAINTAINER=${MAINTAINER:-"Orange Pi <leeboby@aliyun.com>"}

UBOOT_COMMON_DIR=${UBOOT_COMMON_DIR:-/usr/lib/u-boot}
if [[ -z ${VENDOR_DIR:-} ]]; then
	VENDOR_DIR=$(ls -d /usr/lib/linux-u-boot-"${BRANCH}"-"${BOARD}"_* 2>/dev/null | sort -V | tail -1 || true)
fi

DEB_NAME="linux-u-boot-${BRANCH}-${BOARD}_${VERSION}_${ARCH}.deb"
DEB_PATH=${DEB_PATH:-${REPO_ROOT}/output/debs/u-boot/${DEB_NAME}}

die() { echo "ERROR: $*" >&2; exit 1; }

[[ ${EUID} -eq 0 ]] || die "must run as root (needs to read root-owned /usr/lib payload and write output/)"
[[ -n ${VENDOR_DIR} && -d ${VENDOR_DIR} ]] || die "vendor U-Boot payload not found (looked for /usr/lib/linux-u-boot-${BRANCH}-${BOARD}_*); pass VENDOR_DIR=/path/to/payload"
[[ -f ${VENDOR_DIR}/boot0_sdcard.fex ]] || die "${VENDOR_DIR}/boot0_sdcard.fex missing - not a sunxi U-Boot payload"
[[ -f ${UBOOT_COMMON_DIR}/platform_install.sh ]] || die "${UBOOT_COMMON_DIR}/platform_install.sh missing (vendor package not installed?)"

echo "==> payload : ${VENDOR_DIR}"
echo "==> output  : ${DEB_PATH}"

workdir=$(mktemp -d)
trap 'rm -rf "${workdir}"' EXIT

pkgroot=${workdir}/pkg
payload_target=${pkgroot}/usr/lib/linux-u-boot-${BRANCH}-${BOARD}_${VERSION}_${ARCH}
install -d "${payload_target}" "${pkgroot}/usr/lib/u-boot" "${pkgroot}/DEBIAN"

# 1. payload files (fex + dts), byte-for-byte copy of what the vendor image boots with
cp -a "${VENDOR_DIR}"/. "${payload_target}"/

# 2. shared U-Boot helpers installed by every orangepi u-boot package
for f in LICENSE platform_install.sh sun60iw2p1_t736_defconfig; do
	[[ -f ${UBOOT_COMMON_DIR}/${f} ]] || die "${UBOOT_COMMON_DIR}/${f} missing"
	cp -a "${UBOOT_COMMON_DIR}/${f}" "${pkgroot}/usr/lib/u-boot/"
done

# 3. control - package name matches the vendor package so upgrades/removals behave
cat > "${pkgroot}/DEBIAN/control" <<-EOF
	Package: linux-u-boot-${BOARD}-${BRANCH}
	Version: ${VERSION}
	Architecture: ${ARCH}
	Maintainer: ${MAINTAINER}
	Installed-Size: 1
	Section: kernel
	Priority: optional
	Provides: orangepi-u-boot
	Replaces: orangepi-u-boot
	Conflicts: orangepi-u-boot, u-boot-sunxi
	Description: U-Boot payload for Orange Pi 4 Pro (repackaged vendor build)
	 Vendor sunxi U-Boot (boot0 + boot_package) for Allwinner A733 /
	 sun60iw2, repackaged on an aarch64 host because the upstream
	 uboot_custom_postprocess step requires x86-64 only tooling.
EOF

# 4. build
install -d "$(dirname "${DEB_PATH}")"
dpkg-deb --build --root-owner-group "${pkgroot}" "${DEB_PATH}" > /dev/null
echo "==> built   : ${DEB_PATH} ($(stat -c %s "${DEB_PATH}") bytes)"

# 5. self-check
dpkg-deb -f "${DEB_PATH}" Package Version Architecture
dpkg-deb -c "${DEB_PATH}" | awk '{print $6}' | grep -E 'boot0_sdcard.fex|boot_package.fex|platform_install.sh' \
	|| die "self-check failed: expected payload files are missing from ${DEB_PATH}"

echo "OK. scripts/main.sh will now skip compile_uboot() for BOARD=${BOARD} BRANCH=${BRANCH}."
