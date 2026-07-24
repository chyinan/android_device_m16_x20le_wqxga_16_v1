# TWRP Device Tree for M16 Tablet (MediaTek MT6797)

Device tree for building TWRP 9.0 recovery for the M16 tablet (`x20le_wqxga_16_v1`), a MediaTek MT6797 (Helio X20) based device running Android 8.0.

## Device Specifications

| Item | Value |
|---|---|
| SoC | MediaTek MT6797 (Helio X20) |
| Architecture | ARM64 + ARM (big.LITTLE) |
| Display | 2560×1600, landscape native |
| Touch | ELAN USB HID (04f3:2f05), hid-multitouch |
| Android Version | 8.0 (SDK 26), A-only Treble |
| Recovery Partition | 16 MiB |
| Encryption | FDE (Full Disk Encryption, default_password) |
| Gadget | musb-hdrc, legacy android_usb (configfs=0) |

## Features

- TWRP 9.0 based, built against Omni 9.0 (android-9.0.0_r47)
- Landscape UI at native 2560×1600 (landscape_hdpi theme)
- ELAN USB touch with hotplug recovery and virtual input blacklist
- FDE crypto support (read-only probe + full read-write in recovery)
- MTP support via legacy android_usb
- Language: English + Simplified Chinese (font subsetted for 16 MiB limit)
- Standard backup/restore/wipe for system, vendor, data, cache, boot, recovery
- Size-optimized: excludes 32-bit linker, UBSan runtime, libbacktrace, NTFS, exFAT

## Prerequisites

Build from TWRP's minimal manifest for Android 9.0:

```bash
repo init -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_omni.git -b twrp-9.0
repo sync
```

Then apply the additional Skia dependency fix:

```bash
# frameworks/base/hwui requires external/skia which the minimal manifest omits
cp scripts/twrp9-local-manifest.xml .repo/local_manifests/skia.xml
repo sync external/skia
```

## Applying Patches

The patches under `patches/` are required for this device. Apply them in order:

```bash
# TWRP patches (bootable/recovery)
cd bootable/recovery
git apply ../../device/m16/x20le_wqxga_16_v1/patches/twrp-9.0/0001-allow-device-size-exclusions.patch
git apply ../../device/m16/x20le_wqxga_16_v1/patches/twrp-9.0/0002-allow-device-to-exclude-libbacktrace.patch
git apply ../../device/m16/x20le_wqxga_16_v1/patches/twrp-9.0/0003-reset-hotplug-input-state.patch
git apply ../../device/m16/x20le_wqxga_16_v1/patches/twrp-9.0/0004-allow-language-whitelist.patch
git apply ../../device/m16/x20le_wqxga_16_v1/patches/twrp-9.0/0005-add-fde-readonly-probe-api.patch
git apply ../../device/m16/x20le_wqxga_16_v1/patches/twrp-9.0/0006-allow-fde-only-crypto.patch
git apply ../../device/m16/x20le_wqxga_16_v1/patches/twrp-9.0/0007-detect-same-second-input-hotplug.patch
git apply ../../device/m16/x20le_wqxga_16_v1/patches/twrp-9.0/0008-log-input-hotplug-reload-reason.patch
cd ../..

# Android 9.0 build system patch (build/make)
cd build/make
git apply ../../device/m16/x20le_wqxga_16_v1/patches/android-9.0/0001-allow-product-to-exclude-charger.patch
cd ../..

# Apply font subsetting
python3 device/m16/x20le_wqxga_16_v1/scripts/subset-twrp-language-font.py \
  --font bootable/recovery/gui/theme/extra-languages/fonts/DroidSansFallback.ttf \
  --language-xml bootable/recovery/gui/theme/common/languages/en.xml \
  --language-xml bootable/recovery/gui/theme/extra-languages/languages/zh_CN.xml \
  --output device/m16/x20le_wqxga_16_v1/recovery/root/twres/fonts/DroidSansFallback.ttf
```

Or use the bundled build script which handles all of the above automatically:

```bash
export TWRP_SOURCE_ROOT=/path/to/omni-9.0
bash device/m16/x20le_wqxga_16_v1/scripts/build-twrp9-recovery.sh
```

## Building

```bash
cd /path/to/omni-9.0
. build/envsetup.sh
lunch omni_x20le_wqxga_16_v1-eng
mka recoveryimage -j$(nproc)
```

The built image will be at `out/target/product/x20le_wqxga_16_v1/recovery.img`.

Build verification:

```bash
# Check ELF dependency closure and filesystem structure
device/m16/x20le_wqxga_16_v1/scripts/build-twrp9-recovery.sh
# sets TWRP_PATCH_ONLY=1 to skip the build (patches only)
```

## Patch Descriptions

### TWRP Patches (`patches/twrp-9.0/`)

| # | File | Purpose |
|---|---|---|
| 0001 | allow-device-size-exclusions | Allow devices to exclude 32-bit linker and UBSan runtime when no 32-bit ELFs exist |
| 0002 | allow-device-to-exclude-libbacktrace | Allow excluding libbacktrace when its dependency closure is incomplete |
| 0003 | reset-hotplug-input-state | Clear blacklist state on input slot reuse (fixes ELAN re-enumeration after screen-off) |
| 0004 | allow-language-whitelist | Per-device language and font whitelist to save space |
| 0005 | add-fde-readonly-probe-api | New API: `cryptfs_probe_passwd_readonly()` for read-only crypto probing |
| 0006 | allow-fde-only-crypto | Allow FDE-only crypto builds without FBE dependencies |
| 0007 | detect-same-second-input-hotplug | Detect input hotplug events within the same second |
| 0008 | log-input-hotplug-reload-reason | Diagnostic logging for input reload decisions |

### AOSP Patches (`patches/android-9.0/`)

| # | File | Purpose |
|---|---|---|
| 0001 | allow-product-to-exclude-charger | Allow 16 MiB recovery devices to exclude the charger binary |

## Device-Specific Notes

### Display
The panel native mode is landscape 2560×1600. Android's `ro.sf.hwrotation=270` only affects SurfaceFlinger and cannot be directly applied to TWRP. This device tree uses `TW_THEME := landscape_hdpi` and `TW_ROTATION := 0`.

### Touch
The ELAN touch controller (04f3:2f05) connects via a dedicated USB host bus. When the screen times out, the host bus powers down and the touch device disappears (hot-unplug). This tree:
- Disables screen timeout in recovery (`TW_NO_SCREEN_TIMEOUT := true`)
- Blacklists the virtual `mtk-tpd` input (no real touch events)
- Uses hotplug-aware input re-scanning (patch 0003/0007/0008)

### Encryption
The device uses FDE with `default_password`. The `fde_probe` binary performs a read-only dm-crypt mapping to verify crypto functionality without modifying /data. The recovery itself mounts /data read-write for standard TWRP operations (backup, wipe, etc.).

### 16 MiB Recovery Partition
This is a tight constraint. The device tree:
- Excludes 32-bit linker and UBSan runtime (no 32-bit consumers in ramdisk)
- Excludes libbacktrace, NTFS-3G, exFAT, bash, nano, Python, tzdata
- Uses font subsetting to ~200KB for en + zh_CN
- Disables CFI which would pull in UBSan runtime

## Flashing

The recovery image must fit within 16,777,216 bytes. Use SP Flash Tool with the MT6797 scatter file, or flash directly:

```bash
# Via fastboot (if unlocked)
fastboot flash recovery recovery.img

# Via dd (from root shell or existing TWRP)
dd if=recovery.img of=/dev/block/platform/mtk-msdc.0/11230000.msdc0/by-name/recovery
```

## Credits

- Team Win Recovery Project
- OmniROM
- minimal-manifest-twrp
- MediaTek / MT6797 reference trees

## License

Apache 2.0 — see [LICENSE](LICENSE).
