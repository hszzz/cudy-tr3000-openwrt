#!/usr/bin/env bash
set -euo pipefail

OPENWRT_VERSION="${OPENWRT_VERSION:-25.12.2}"
TARGET="${TARGET:-mediatek}"
SUBTARGET="${SUBTARGET:-filogic}"
PROFILE="${1:-${PROFILE:-cudy_tr3000-v1}}"
ARCH="x86_64"
BASE_URL="https://downloads.openwrt.org/releases/${OPENWRT_VERSION}/targets/${TARGET}/${SUBTARGET}"
IMAGEBUILDER="openwrt-imagebuilder-${OPENWRT_VERSION}-${TARGET}-${SUBTARGET}.Linux-${ARCH}"
ARCHIVE="${IMAGEBUILDER}.tar.zst"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${ROOT_DIR}/.work"
DIST_DIR="${ROOT_DIR}/dist"

mkdir -p "${WORK_DIR}" "${DIST_DIR}"
cd "${WORK_DIR}"

if [[ ! -d "${IMAGEBUILDER}" ]]; then
  echo "Downloading ${ARCHIVE}..."
  curl -fL --retry 3 -o "${ARCHIVE}" "${BASE_URL}/${ARCHIVE}"
  tar --zstd -xf "${ARCHIVE}"
fi

mapfile -t PACKAGE_LINES < <(grep -Ev '^[[:space:]]*(#|$)' "${ROOT_DIR}/packages.txt")
PACKAGES="${PACKAGE_LINES[*]}"

cd "${IMAGEBUILDER}"

echo "Building OpenWrt ${OPENWRT_VERSION} for profile ${PROFILE}"
make image \
  PROFILE="${PROFILE}" \
  PACKAGES="${PACKAGES}" \
  FILES="${ROOT_DIR}/files"

rm -rf "${DIST_DIR:?}/"*
find bin/targets -type f \( -name '*.bin' -o -name '*.ubi' -o -name '*.itb' -o -name 'sha256sums' -o -name '*.manifest' \) -exec cp -v {} "${DIST_DIR}/" \;

echo
printf 'Build complete. Output files:\n'
ls -lh "${DIST_DIR}"
