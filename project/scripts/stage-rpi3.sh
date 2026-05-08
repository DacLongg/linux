#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <boot_partition_mountpoint> <rootfs_mountpoint>" >&2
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
cp "${DTB_FULL_PATH}" "${BOOT_DIR}/"

make -C "${ROOT_DIR}" O="${OUT_DIR}" ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}" \
  INSTALL_MOD_PATH="${ROOTFS_DIR}" modules_install

echo "Staged to boot: ${BOOT_DIR}"
echo "Staged modules to: ${ROOTFS_DIR}"
