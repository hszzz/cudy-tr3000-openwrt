# Cudy TR3000 OpenWrt — 112M layout

Custom firmware builder for **Cudy TR3000 v1 (128 MiB NAND)** using official OpenWrt `25.12.5` source plus a minimal device-layout patch for the community multi-layout U-Boot `mod-112m` mode.

## What this branch is for

This branch targets the U-Boot WebUI that shows layouts such as:

- `default`
- `mod-112m`

The generated firmware is **not** the official OpenWrt `cudy_tr3000-v1-ubootmod` image. It keeps the existing community U-Boot and adds a `cudy_tr3000-mod` OpenWrt profile whose UBI partition is:

```text
offset: 0x005c0000
size:   0x07000000 (112 MiB)
```

The DTS is based on the stock `mt7981b-cudy-tr3000-v1.dts`; only the model/compatible string and UBI size are overridden.

## Safety

Only use the generated image when the current U-Boot supports the **`mod-112m`** layout on a **TR3000 v1 with 128 MiB NAND**.

Before flashing, keep backups of at least `BL2`, `Factory`, `bdinfo`, and `FIP`. Do not flash this image while the U-Boot layout is set to `default`.

Recommended flashing path:

```text
U-Boot WebUI
  -> select mod-112m
  -> upload openwrt-25.12.5-...-cudy_tr3000-mod-squashfs-sysupgrade.bin
  -> flash without preserving the old OpenWrt configuration
```

## Build design

Unlike the previous ImageBuilder-only setup, this target requires a custom DTS/profile, so CI builds from the official OpenWrt source tag `v25.12.5`.

The build script:

1. checks out official OpenWrt `v25.12.5`;
2. installs official feeds;
3. adds `mt7981b-cudy-tr3000-mod.dts`;
4. derives a `cudy_tr3000-mod` profile from the official `cudy_tr3000-v1` profile and changes `IMAGE_SIZE` from 64 MiB to 112 MiB;
5. makes MediaTek runtime board scripts recognize `cudy,tr3000-mod` alongside the stock TR3000 v1;
6. adds the packages listed in `packages.txt`;
7. builds the firmware from source.

## GitHub Actions

Open **Actions -> Build OpenWrt TR3000 112M -> Run workflow**.

The artifact is named:

```text
openwrt-25.12.5-cudy-tr3000-mod-112m
```

After flashing and booting, verify:

```sh
ubus call system board
cat /proc/mtd
df -h
```

Expected key values are approximately:

```text
board_name: cudy,tr3000-mod
ubi:        0x07000000 (112 MiB)
overlay:    substantially larger than the stock ~42 MiB layout
```

## Custom packages

Edit `packages.txt`. Files under `files/` are copied into the firmware root filesystem.
