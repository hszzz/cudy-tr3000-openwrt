#!/usr/bin/env bash
set -euo pipefail

OPENWRT_VERSION="${OPENWRT_VERSION:-25.12.5}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${ROOT_DIR}/.work"
SRC_DIR="${WORK_DIR}/openwrt"
DIST_DIR="${ROOT_DIR}/dist"
PROFILE="cudy_tr3000-mod"

mkdir -p "${WORK_DIR}" "${DIST_DIR}"

if [[ ! -d "${SRC_DIR}/.git" ]]; then
  git clone --depth 1 --branch "v${OPENWRT_VERSION}" https://github.com/openwrt/openwrt.git "${SRC_DIR}"
else
  git -C "${SRC_DIR}" fetch --depth 1 origin "v${OPENWRT_VERSION}"
  git -C "${SRC_DIR}" reset --hard FETCH_HEAD
  git -C "${SRC_DIR}" clean -fdx
fi

cd "${SRC_DIR}"

./scripts/feeds update -a
./scripts/feeds install -a

# Add the community 112 MiB layout used by the multi-layout U-Boot's mod-112m mode.
cp "${ROOT_DIR}/target/linux/mediatek/dts/mt7981b-cudy-tr3000-mod.dts" \
   target/linux/mediatek/dts/mt7981b-cudy-tr3000-mod.dts

python3 - <<'PY'
from pathlib import Path
import re

mk = Path('target/linux/mediatek/image/filogic.mk')
text = mk.read_text()
pat = re.compile(r'(define Device/cudy_tr3000-v1\n.*?\nendef\nTARGET_DEVICES \+= cudy_tr3000-v1\n)', re.S)
m = pat.search(text)
if not m:
    raise SystemExit('Could not find cudy_tr3000-v1 device block in filogic.mk')
base = m.group(1)
mod = base.replace('Device/cudy_tr3000-v1', 'Device/cudy_tr3000-mod')
mod = mod.replace('TARGET_DEVICES += cudy_tr3000-v1', 'TARGET_DEVICES += cudy_tr3000-mod')
mod = mod.replace('DEVICE_DTS := mt7981b-cudy-tr3000-v1', 'DEVICE_DTS := mt7981b-cudy-tr3000-mod')
mod = mod.replace('DEVICE_VARIANT := v1', 'DEVICE_VARIANT := v1 (112M mod layout)')
mod = mod.replace('IMAGE_SIZE := 65536k', 'IMAGE_SIZE := 114688k')
text = text[:m.end()] + '\n' + mod + text[m.end():]
mk.write_text(text)

# Make all MediaTek runtime board scripts treat cudy,tr3000-mod exactly like stock TR3000 v1.
# This must scan the whole target/linux/mediatek tree, not only mediatek/base-files,
# because filogic-specific network/upgrade scripts live under mediatek/filogic/base-files.
root = Path('target/linux/mediatek')
needle = 'cudy,tr3000-v1|\\\n'
replacement = 'cudy,tr3000-v1|\\\n\tcudy,tr3000-mod|\\\n'
patched = []
for path in root.rglob('*'):
    if not path.is_file():
        continue
    try:
        s = path.read_text()
    except UnicodeDecodeError:
        continue
    if needle in s and 'cudy,tr3000-mod|\\\n' not in s:
        path.write_text(s.replace(needle, replacement))
        patched.append(str(path))

network = Path('target/linux/mediatek/filogic/base-files/etc/board.d/02_network')
if 'cudy,tr3000-mod|\\\n' not in network.read_text():
    raise SystemExit('Failed to patch filogic 02_network for cudy,tr3000-mod')

print('Patched runtime board files:')
for p in patched:
    print('  ', p)
PY

rm -rf files
cp -a "${ROOT_DIR}/files" ./files

cat > .config <<'EOF'
CONFIG_TARGET_mediatek=y
CONFIG_TARGET_mediatek_filogic=y
CONFIG_TARGET_mediatek_filogic_DEVICE_cudy_tr3000-mod=y
CONFIG_TARGET_ROOTFS_SQUASHFS=y
EOF

while IFS= read -r pkg; do
  [[ -z "${pkg}" || "${pkg}" =~ ^[[:space:]]*# ]] && continue
  if [[ "${pkg}" == -* ]]; then
    printf '# CONFIG_PACKAGE_%s is not set\n' "${pkg#-}" >> .config
  else
    printf 'CONFIG_PACKAGE_%s=y\n' "${pkg}" >> .config
  fi
done < "${ROOT_DIR}/packages.txt"

make defconfig
make download -j"$(nproc)"
make -j"$(nproc)" V=s

rm -rf "${DIST_DIR:?}/"*
find bin/targets/mediatek/filogic -maxdepth 1 -type f \
  \( -name '*cudy_tr3000-mod*' -o -name 'sha256sums' -o -name '*.manifest' \) \
  -exec cp -v {} "${DIST_DIR}/" \;

printf '\nBuild complete. Output files:\n'
ls -lh "${DIST_DIR}"
