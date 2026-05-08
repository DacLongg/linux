#!/usr/bin/env bash
set -euo pipefail

WITH_UBOOT=0
if [[ "${1:-}" == "--with-uboot" ]]; then
  WITH_UBOOT=1
  shift
fi

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 [--with-uboot] <boot_partition_mountpoint> <rootfs_mountpoint>" >&2
  exit 1
fi

BOOT_DIR="$1"
ROOTFS_DIR="$2"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BOARD_ENV="${ROOT_DIR}/project/boards/rpi3.env"

# shellcheck source=/dev/null
source "${BOARD_ENV}"

OUT_DIR="${OUT_DIR:-${ROOT_DIR}/out/${BOARD_NAME}}"
ARTIFACT_DIR="${ROOT_DIR}/artifacts/${BOARD_NAME}"
IMAGE_PATH="${OUT_DIR}/arch/arm64/boot/Image"
DTB_FULL_PATH="${OUT_DIR}/${DTB_PATH}"
DTB_FILE_NAME="$(basename "${DTB_FULL_PATH}")"
UBOOT_OUT_DIR="${UBOOT_OUT_DIR:-${ROOT_DIR}/out/u-boot-${BOARD_NAME}}"
UBOOT_BIN_PATH="${UBOOT_BIN_PATH:-${UBOOT_OUT_DIR}/${UBOOT_BINARY}}"
UBOOT_BOOT_KERNEL_NAME="${UBOOT_BOOT_KERNEL_NAME:-Image}"
ROOTFS_OVERLAY_DIR="${ROOTFS_OVERLAY_DIR:-${ROOT_DIR}/project/rootfs-overlay}"
SAMPLE_APP_SRC="${SAMPLE_APP_SRC:-${ROOT_DIR}/project/apps/sample-app/main.c}"
SAMPLE_APP_BUILD_SCRIPT="${ROOT_DIR}/project/scripts/build-sample-app.sh"

if [[ ! -f "${IMAGE_PATH}" ]]; then
  echo "Missing kernel image: ${IMAGE_PATH}" >&2
  exit 1
fi

if [[ ! -f "${DTB_FULL_PATH}" ]]; then
  echo "Missing dtb: ${DTB_FULL_PATH}" >&2
  exit 1
fi

mkdir -p "${ARTIFACT_DIR}"
cp "${IMAGE_PATH}" "${ARTIFACT_DIR}/${KERNEL_BOOT_NAME}"
cp "${DTB_FULL_PATH}" "${ARTIFACT_DIR}/"

cp "${ARTIFACT_DIR}/${KERNEL_BOOT_NAME}" "${BOOT_DIR}/${KERNEL_BOOT_NAME}"
cp "${ARTIFACT_DIR}/${DTB_FILE_NAME}" "${BOOT_DIR}/"

make -C "${ROOT_DIR}" O="${OUT_DIR}" ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}" \
  INSTALL_MOD_PATH="${ROOTFS_DIR}" modules_install

if [[ -d "${ROOTFS_OVERLAY_DIR}" ]]; then
  cp -a "${ROOTFS_OVERLAY_DIR}/." "${ROOTFS_DIR}/"
fi

if [[ -f "${SAMPLE_APP_SRC}" ]]; then
  "${SAMPLE_APP_BUILD_SCRIPT}" "${ROOTFS_DIR}/usr/local/bin/sample-app"
fi

if [[ "${WITH_UBOOT}" -eq 1 ]]; then
  if [[ ! -f "${UBOOT_BIN_PATH}" ]]; then
    echo "Missing U-Boot binary: ${UBOOT_BIN_PATH}" >&2
    echo "Run ./project/scripts/build-uboot-rpi3.sh first or set UBOOT_BIN_PATH." >&2
    exit 1
  fi

  cp "${UBOOT_BIN_PATH}" "${ARTIFACT_DIR}/${UBOOT_BINARY}"
  cp "${IMAGE_PATH}" "${ARTIFACT_DIR}/${UBOOT_BOOT_KERNEL_NAME}"

  cp "${ARTIFACT_DIR}/${UBOOT_BINARY}" "${BOOT_DIR}/${UBOOT_BINARY}"
  cp "${ARTIFACT_DIR}/${UBOOT_BOOT_KERNEL_NAME}" "${BOOT_DIR}/${UBOOT_BOOT_KERNEL_NAME}"

  mkdir -p "${BOOT_DIR}/extlinux"
  BOOTARGS="${UBOOT_DEFAULT_BOOTARGS}"
  if [[ -f "${BOOT_DIR}/cmdline.txt" ]]; then
    BOOTARGS="$(tr -d '\r' < "${BOOT_DIR}/cmdline.txt")"
  fi

  cat > "${BOOT_DIR}/extlinux/extlinux.conf" <<EOF
menu title ${BOARD_NAME} boot menu
timeout 20
default linux

label linux
  kernel /${UBOOT_BOOT_KERNEL_NAME}
  fdt /${DTB_FILE_NAME}
  append ${BOOTARGS}
EOF

  cat > "${BOOT_DIR}/config.uboot.txt" <<'EOF'
# Add/merge these lines into config.txt to chainload U-Boot
arm_64bit=1
enable_uart=1
kernel=u-boot.bin
EOF
fi

echo "Staged to boot: ${BOOT_DIR}"
echo "Staged modules to: ${ROOTFS_DIR}"
if [[ -d "${ROOTFS_OVERLAY_DIR}" ]]; then
  echo "Applied rootfs overlay: ${ROOTFS_OVERLAY_DIR}"
fi
if [[ -f "${SAMPLE_APP_SRC}" ]]; then
  echo "Built and staged C sample app: ${ROOTFS_DIR}/usr/local/bin/sample-app"
fi
if [[ "${WITH_UBOOT}" -eq 1 ]]; then
  echo "U-Boot staged: ${BOOT_DIR}/${UBOOT_BINARY}"
  echo "U-Boot boot menu: ${BOOT_DIR}/extlinux/extlinux.conf"
  echo "Merge snippet into config.txt: ${BOOT_DIR}/config.uboot.txt"
fi
