#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BOARD_ENV="${ROOT_DIR}/project/boards/rpi3.env"

# shellcheck source=/dev/null
source "${BOARD_ENV}"

if [[ -z "${UBOOT_SRC_DIR:-}" ]]; then
  UBOOT_SRC_DIR="${ROOT_DIR}/third_party/u-boot"
elif [[ "${UBOOT_SRC_DIR}" != /* ]]; then
  UBOOT_SRC_DIR="${ROOT_DIR}/${UBOOT_SRC_DIR}"
fi
UBOOT_OUT_DIR="${UBOOT_OUT_DIR:-${ROOT_DIR}/out/u-boot-${BOARD_NAME}}"
UBOOT_ARTIFACT_DIR="${ROOT_DIR}/artifacts/${BOARD_NAME}"
UBOOT_FRAGMENT="${UBOOT_FRAGMENT:-${ROOT_DIR}/project/configs/uboot-${BOARD_NAME}.fragment}"
JOBS="${JOBS:-$(nproc)}"

if [[ ! -f "${UBOOT_SRC_DIR}/Makefile" ]]; then
  echo "Missing U-Boot source at: ${UBOOT_SRC_DIR}" >&2
  echo "Set UBOOT_SRC_DIR to your U-Boot tree path." >&2
  exit 1
fi

if [[ ! -f "${UBOOT_SRC_DIR}/configs/${UBOOT_DEFCONFIG}" ]]; then
  echo "Missing U-Boot defconfig: ${UBOOT_DEFCONFIG}" >&2
  echo "Available Raspberry Pi defconfigs:" >&2
  ls "${UBOOT_SRC_DIR}/configs"/rpi*defconfig 2>/dev/null | xargs -n1 basename >&2 || true
  exit 1
fi

if ! command -v "${UBOOT_CROSS_COMPILE}gcc" >/dev/null 2>&1; then
  echo "Missing toolchain: ${UBOOT_CROSS_COMPILE}gcc" >&2
  exit 1
fi

mkdir -p "${UBOOT_OUT_DIR}" "${UBOOT_ARTIFACT_DIR}"

make -C "${UBOOT_SRC_DIR}" O="${UBOOT_OUT_DIR}" ARCH="${UBOOT_ARCH}" CROSS_COMPILE="${UBOOT_CROSS_COMPILE}" "${UBOOT_DEFCONFIG}"

if [[ -f "${UBOOT_FRAGMENT}" ]]; then
  "${UBOOT_SRC_DIR}/scripts/kconfig/merge_config.sh" -m -O "${UBOOT_OUT_DIR}" \
    "${UBOOT_OUT_DIR}/.config" "${UBOOT_FRAGMENT}"
  make -C "${UBOOT_SRC_DIR}" O="${UBOOT_OUT_DIR}" ARCH="${UBOOT_ARCH}" CROSS_COMPILE="${UBOOT_CROSS_COMPILE}" olddefconfig
fi

# If host misses gnutls headers and fragment does not disable it, force disable.
if ! printf '#include <gnutls/gnutls.h>\n' | "${CC:-cc}" -E - >/dev/null 2>&1; then
  if grep -q '^CONFIG_TOOLS_MKEFICAPSULE=y' "${UBOOT_OUT_DIR}/.config" && [[ -x "${UBOOT_SRC_DIR}/scripts/config" ]]; then
    "${UBOOT_SRC_DIR}/scripts/config" --file "${UBOOT_OUT_DIR}/.config" -d TOOLS_MKEFICAPSULE
    make -C "${UBOOT_SRC_DIR}" O="${UBOOT_OUT_DIR}" ARCH="${UBOOT_ARCH}" CROSS_COMPILE="${UBOOT_CROSS_COMPILE}" olddefconfig
  fi
fi

make -C "${UBOOT_SRC_DIR}" O="${UBOOT_OUT_DIR}" ARCH="${UBOOT_ARCH}" CROSS_COMPILE="${UBOOT_CROSS_COMPILE}" -j"${JOBS}"

if [[ ! -f "${UBOOT_OUT_DIR}/${UBOOT_BINARY}" ]]; then
  echo "Build finished but missing ${UBOOT_BINARY} in ${UBOOT_OUT_DIR}" >&2
  exit 1
fi

cp "${UBOOT_OUT_DIR}/${UBOOT_BINARY}" "${UBOOT_ARTIFACT_DIR}/${UBOOT_BINARY}"

echo "U-Boot build complete: ${UBOOT_OUT_DIR}"
echo "U-Boot binary: ${UBOOT_OUT_DIR}/${UBOOT_BINARY}"
echo "Artifact: ${UBOOT_ARTIFACT_DIR}/${UBOOT_BINARY}"
