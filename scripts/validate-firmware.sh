#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${1:-${ROOT_DIR}/dist}"
EXPECTED_BOARD="cudy_tr3000-mod"
EXPECTED_COMPAT="cudy,tr3000-mod"
EXPECTED_MODEL="Cudy TR3000 v1 112M"
EXPECTED_UBI_REG='reg = <0x5c0000 0x7000000>;'

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

cd "${DIST_DIR}"

mapfile -t SYSUPGRADES < <(find . -maxdepth 1 -type f -name '*cudy_tr3000-mod-squashfs-sysupgrade.bin' -printf '%f\n')
[[ ${#SYSUPGRADES[@]} -eq 1 ]] || fail "expected exactly one TR3000 mod sysupgrade image, found ${#SYSUPGRADES[@]}"
SYSUPGRADE="${SYSUPGRADES[0]}"

mapfile -t INITRAMFS < <(find . -maxdepth 1 -type f -name '*cudy_tr3000-mod-initramfs-kernel.bin' -printf '%f\n')
[[ ${#INITRAMFS[@]} -eq 1 ]] || fail "expected exactly one TR3000 mod initramfs image, found ${#INITRAMFS[@]}"

[[ -f sha256sums ]] || fail "sha256sums is missing"
[[ -f "${ROOT_DIR}/target/linux/mediatek/dts/mt7981b-cudy-tr3000-mod.dts" ]] || fail "112M DTS source is missing"

grep -Fq "${EXPECTED_UBI_REG}" "${ROOT_DIR}/target/linux/mediatek/dts/mt7981b-cudy-tr3000-mod.dts" \
  || fail "DTS UBI boundary is not 0x5c0000 + 0x7000000"
grep -Fq "compatible = \"${EXPECTED_COMPAT}\", \"mediatek,mt7981\";" \
  "${ROOT_DIR}/target/linux/mediatek/dts/mt7981b-cudy-tr3000-mod.dts" \
  || fail "DTS compatible is not ${EXPECTED_COMPAT}"

# Verify only the files copied into dist, avoiding failures for unrelated target hashes.
grep 'cudy_tr3000-mod' sha256sums | sha256sum -c -

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

tar -xf "${SYSUPGRADE}" -C "${TMP_DIR}"
CONTROL="$(find "${TMP_DIR}" -type f -name CONTROL -print -quit)"
KERNEL="$(find "${TMP_DIR}" -type f -name kernel -print -quit)"
ROOTFS="$(find "${TMP_DIR}" -type f -name root -print -quit)"

[[ -n "${CONTROL}" && -f "${CONTROL}" ]] || fail "sysupgrade CONTROL is missing"
[[ -n "${KERNEL}" && -f "${KERNEL}" ]] || fail "sysupgrade kernel is missing"
[[ -n "${ROOTFS}" && -f "${ROOTFS}" ]] || fail "sysupgrade rootfs is missing"

grep -Fxq "BOARD=${EXPECTED_BOARD}" "${CONTROL}" \
  || fail "sysupgrade BOARD is not ${EXPECTED_BOARD}"

# The kernel is a FIT/FDT container. These strings come from the embedded device tree;
# checking them catches accidental fallback to the stock or official ubootmod profile.
strings "${KERNEL}" | grep -Fxq "${EXPECTED_COMPAT}" \
  || fail "kernel FIT does not contain ${EXPECTED_COMPAT}"
strings "${KERNEL}" | grep -Fq "${EXPECTED_MODEL}" \
  || fail "kernel FIT does not contain model '${EXPECTED_MODEL}'"

# Guard against accidentally shipping one of the incompatible profiles.
if strings "${KERNEL}" | grep -Fxq 'cudy,tr3000-v1-ubootmod'; then
  fail "kernel unexpectedly contains official cudy,tr3000-v1-ubootmod profile"
fi

SIZE_BYTES="$(stat -c '%s' "${SYSUPGRADE}")"
if (( SIZE_BYTES < 4 * 1024 * 1024 || SIZE_BYTES > 64 * 1024 * 1024 )); then
  fail "unexpected sysupgrade size: ${SIZE_BYTES} bytes"
fi

cat <<EOF
Firmware validation passed:
  sysupgrade : ${SYSUPGRADE}
  board      : ${EXPECTED_BOARD}
  compatible : ${EXPECTED_COMPAT}
  model      : ${EXPECTED_MODEL}
  UBI layout : offset 0x5c0000, size 0x7000000 (112 MiB)
  size       : ${SIZE_BYTES} bytes
  sha256     : verified
EOF
