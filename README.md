# Cudy TR3000 OpenWrt

Personal OpenWrt firmware builder for Cudy TR3000, based on the official OpenWrt ImageBuilder.

## Current baseline

- OpenWrt: `25.12.2`
- Target: `mediatek/filogic`
- Devices built by CI:
  - `cudy_tr3000-v1` (128 MB flash variant)
  - `cudy_tr3000-256mb-v1` (256 MB flash variant)
- Build method: official OpenWrt ImageBuilder
- CI: GitHub Actions

> **Important:** Do not flash the 128 MB image on a 256 MB device, or the 256 MB image on a 128 MB device. Confirm the hardware variant before flashing.

## Repository layout

```text
.
├── .github/workflows/build-openwrt.yml
├── files/
│   └── etc/uci-defaults/99-personal-init
├── scripts/build.sh
├── packages.txt
└── README.md
```

## Local build

On a Linux x86_64 host:

```bash
./scripts/build.sh cudy_tr3000-v1
```

or:

```bash
./scripts/build.sh cudy_tr3000-256mb-v1
```

Generated firmware is copied to `dist/`.

## GitHub Actions

The workflow builds both TR3000 variants on every manual dispatch and when build-related files are changed on `main`.

Open **Actions → Build OpenWrt → Run workflow** to trigger a build manually. The generated firmware is uploaded as a workflow artifact.

## Confirm your TR3000 variant

From the router over SSH, collect:

```sh
ubus call system board
cat /proc/mtd
dmesg | grep -Ei 'spi|nand|flash'
```

Use those results to determine whether the device has 128 MB or 256 MB flash before flashing any generated image.

## Roadmap

After the clean baseline is verified, planned customizations can be added incrementally:

- custom LAN/VLAN layout
- policy routing
- Mihomo + TPROXY
- WireGuard
- NAS proxy failover
- reproducible personal defaults through `uci-defaults`

Keeping those features incremental makes upgrades and troubleshooting much safer than maintaining a large fork of OpenWrt.
