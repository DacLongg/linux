#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

make -C "${ROOT_DIR}" mrproper
rm -rf "${ROOT_DIR}/out" "${ROOT_DIR}/artifacts"
mkdir -p "${ROOT_DIR}/artifacts"

echo "Clean complete"
