#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <output_binary_path>" >&2
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BOARD_ENV="${ROOT_DIR}/project/boards/rpi3.env"
SRC="${ROOT_DIR}/project/apps/sample-app/main.c"
OUT="$1"

# shellcheck source=/dev/null
source "${BOARD_ENV}"

CC_BIN="${CC_BIN:-${CROSS_COMPILE}gcc}"

if [[ ! -f "${SRC}" ]]; then
  echo "Missing source: ${SRC}" >&2
  exit 1
fi

if ! command -v "${CC_BIN}" >/dev/null 2>&1; then
  echo "Missing compiler: ${CC_BIN}" >&2
  exit 1
fi

mkdir -p "$(dirname "${OUT}")"
"${CC_BIN}" -O2 -Wall -Wextra -o "${OUT}" "${SRC}"

echo "Built sample-app: ${OUT}"
