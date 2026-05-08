#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BOARD_ENV="${ROOT_DIR}/project/boards/rpi3.env"
FRAGMENT="${ROOT_DIR}/project/configs/rpi3.fragment"

# shellcheck source=/dev/null
source "${BOARD_ENV}"

OUT_DIR="${OUT_DIR:-${ROOT_DIR}/out/${BOARD_NAME}}"
JOBS="${JOBS:-$(nproc)}"
DTB_MAKE_TARGET="${DTB_PATH#arch/arm64/boot/dts/}"
ALL_DTBS=0
if [[ "${1:-}" == "--all-dtbs" ]]; then
  ALL_DTBS=1
  shift
fi

if [[ $# -eq 0 ]]; then
  if [[ "${ALL_DTBS}" -eq 1 ]]; then
    TARGETS=(Image modules dtbs)
  else
    TARGETS=(Image modules "${DTB_MAKE_TARGET}")
  fi
else
  TARGETS=("$@")
fi

if ! command -v "${CROSS_COMPILE}gcc" >/dev/null 2>&1; then
  echo "Missing toolchain: ${CROSS_COMPILE}gcc" >&2
  exit 1
fi

mkdir -p "${OUT_DIR}"

make -C "${ROOT_DIR}" O="${OUT_DIR}" ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}" "${DEFCONFIG}"
"${ROOT_DIR}/scripts/kconfig/merge_config.sh" -m -O "${OUT_DIR}" "${OUT_DIR}/.config" "${FRAGMENT}"
make -C "${ROOT_DIR}" O="${OUT_DIR}" ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}" olddefconfig
make -C "${ROOT_DIR}" O="${OUT_DIR}" ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}" -j"${JOBS}" "${TARGETS[@]}"

echo "Build complete: ${OUT_DIR}"
echo "Kernel image: ${OUT_DIR}/arch/arm64/boot/Image"
echo "DTB: ${OUT_DIR}/${DTB_PATH}"
