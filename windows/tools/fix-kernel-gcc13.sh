#!/usr/bin/env bash
# 修复 Linux 5.4 在 GCC 13 下 libahci 的 array_index_nospec 断言。
set -euo pipefail

KDIR="${1:-/home/orangepi-build/kernel/orange-pi-5.4}"
FILE="${KDIR}/drivers/ata/libahci.c"

[[ -f "${FILE}" ]] || { echo "未找到 ${FILE}" >&2; exit 1; }

sed -i 's/array_index_nospec(pmp, EM_MAX_SLOTS)/array_index_nospec(pmp, (int)EM_MAX_SLOTS)/' "${FILE}"

cd "${KDIR}"
git diff -- drivers/ata/libahci.c
