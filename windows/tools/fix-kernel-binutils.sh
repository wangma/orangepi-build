#!/usr/bin/env bash
# 修复 Linux 5.4 汇编里旧式 #alloc/#execinstr 段标志与新 binutils 不兼容的问题。
set -euo pipefail

KDIR="${1:-/home/orangepi-build/kernel/orange-pi-5.4}"
MM="${KDIR}/arch/arm/mm"

[[ -d "${MM}" ]] || { echo "未找到内核源码目录: ${MM}" >&2; exit 1; }

find "${MM}" -maxdepth 1 -name '*.S' -print0 |
	xargs -0 sed -i 's/#alloc, #execinstr/"ax"/g; s/#alloc/"a"/g'

cd "${KDIR}"
git diff -- arch/arm/mm
