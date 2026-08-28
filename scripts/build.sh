#!/usr/bin/env bash
set -euo pipefail

OPENWRT_VERSION="${OPENWRT_VERSION:-25.12.5}"
TARGET="${TARGET:-mediatek}"
SUBTARGET="${SUBTARGET:-filogic}"
PROFILE="${1:-${PROFILE:-cudy_tr3000-v1-ubootmod}}"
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

if ! make info | grep -Fq "${PROFILE}"; then
  echo "ERROR: profile '${PROFILE}' is not present in OpenWrt ${OPENWRT_VERSION} ImageBuilder." >&2
  echo "Available Cudy TR3000 profiles:" >&2
  make info | grep -i -A 3 -B 1 'cudy.*tr3000' >&2 || true
  exit 1
fi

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
