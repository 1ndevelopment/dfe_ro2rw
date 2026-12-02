<div align="center">

# ANI-DFE-RO2RW — Universal DFE + RO2RW

**Convert Read-Only Android 10+ Dynamic `super` Partitions (`EROFS` / `F2FS` / `RO-EXT4`) to Read-Write (`EXT4`) & Disable Force Encryption (`DFE`) — Directly in Custom Recovery with a Material 3 Touch GUI!**

[![Build & Release](https://github.com/Miustone/ANI-DFE-RO2RW/actions/workflows/release.yml/badge.svg)](https://github.com/Miustone/ANI-DFE-RO2RW/actions/workflows/release.yml)
[![GitHub Release](https://img.shields.io/github/v/release/Miustone/ANI-DFE-RO2RW?include_prereleases&label=Release&color=0099CC)](https://github.com/Miustone/ANI-DFE-RO2RW/releases)
[![UI Engine](https://img.shields.io/badge/UI-ANI%20V26.12--RC4%20%2B%20ANF-0099CC)](https://github.com/Miustone/AROMA-Next-Installer)
[![CI Action](https://img.shields.io/badge/CI-aroma--next--action%40v1-6f42c1)](https://github.com/Miustone/aroma-next-action)
[![Upstream](https://img.shields.io/badge/Upstream-1ndevelopment%2Fdfe__ro2rw-222222)](https://github.com/1ndevelopment/dfe_ro2rw)
[![License](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

[Quick Start (Recovery ZIP)](#quick-start-custom-recovery-touch-gui) • [Features](#features) • [Zero-Bloat CI Magic](#zero-bloat-ci-magic-miustonearoma-next-actionv1) • [CLI & Linux Usage](#cli-termux--linux-image-mode) • [Changelog](CHANGELOG.md)

</div>

---

> [!IMPORTANT]
> **🚀 FULL TOUCH GUI EVERYWHERE — Bye-bye Volume-Key menus! (`ANI V26.12-RC4`)**
> Flash **ANY** ANI ZIP (Modules, AnyKernel3 Kernels, Demo, ANF Filemanager, **`ANI-DFE-RO2RW.zip`**) directly inside **Magisk, KernelSU & APatch Manager** or **Custom Recovery** — opens the **exact same 60–120Hz Material 3 Touch GUI + Stereo Speaker Audio**, with **1-Tap Recovery Handover** (`openrecoveryscript` + preset replay) for live partition writes! *(Automatic Volume-Key fallback on Android <10 / headless)*
> - **Build Only (Safe):** Runs directly in Android!
> - **Direct Flash / DFE / Restore Backup:** Configure every option & slider in Android → 1 tap on **Reboot & Flash** automatically reboots into TWRP / OrangeFox / AERA and flashes everything unattended!

> [!CAUTION]
> **Use at your own risk!** Modifying the `super` partition or disabling encryption can cause bootloops, data loss, or require reflashing stock `super`/`vbmeta`. Make sure you have **10–15 GB free storage**, a full backup of important data, and Fastboot / Custom Recovery access. If your ROM enforces **AVB / dm-verity**, disable verification on `vbmeta`:
> ```bash
> fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
> ```

---

## Quick Start (Custom Recovery Touch GUI)

No PC, no `adb push`, no typing terminal menus:

1. Download **`ANI-DFE-RO2RW.zip`** from **[GitHub Releases](https://github.com/Miustone/ANI-DFE-RO2RW/releases)** and copy it to your phone.
2. Flash it in **Custom Recovery** (**TWRP**, **OrangeFox**, **AERA Recovery**, **PitchBlack**) **OR directly inside Magisk / KernelSU / APatch Manager (`BOOTMODE=1` — Universal Root-App Bridge!)** — launches the full **60–120Hz AMOLED Modern Material 3 Touch GUI + Stereo Audio** (`ANI`). When you select a live partition write (*Direct Flash*, *DFE*, or *Restore*) from Android, ANI's **1-Tap Recovery Handover** saves your choices, writes `openrecoveryscript`, reboots into Custom Recovery, and flashes automatically!
3. **Screen 1 (Live Pre-Flight Dashboard):** Automatically detects your device, active A/B slot, `super` block device & exact size in GB, live free space on `/data`, `/sdcard`, and external MicroSD, plus any existing `super_backup.img`.
4. **Screen 2 (Operation Hub):** Pick **RO2RW Only**, **DFE + RO2RW**, **DFE Only**, **Flash Existing RW `super`**, **Restore Original `super` Backup**, or launch **AROMA-Next-Filemanager (`ANF`)**.
5. **Screen 3–5 (Workspace, Safe Mode & Extra RW Slider):** Pick your fastest/largest workspace, choose **Build Only (Safe)** vs. **Build & Direct Flash**, toggle backup, and set extra free RW EXT4 space per partition (`0–512 MB` via interactive `slider(...)`).
6. **Screen 6–7 (Review, Confirmation & Live Log):** Review everything, confirm any live partition write, watch real-time progress & logs, and reboot cleanly!

---

## Features

- **RO2RW (Read-Only to Read-Write Dynamic `super`):**
  - Dumps the live `super` block device (`lpdump` / `lpunpack`).
  - Converts read-only **EROFS**, **F2FS**, and **RO-EXT4** logical partitions (`system`, `vendor`, `product`, `system_ext`, `odm`, ...) into writable **EXT4** images (`make_ext4fs`, `erofs`, `e2fsck`, `resize2fs`).
  - Optional extra free RW headroom per partition (`SUPERRW_EXTRA_MB`, `0–512 MB` via ANI `slider(...)`) with automatic safe shrink-to-fit (`resize2fs -M`) if the total approaches the `super` device budget.
  - Repacks a valid `super_rw.img` (`lpmake`) preserving exact slot metadata & partition groups.
- **Disable Force Encryption (`DFE`):**
  - Patches `fstab.*` and `.rc` files across converted/live partitions.
  - Unpacks, patches, backs up, and repacks `boot`, `vendor_boot`, and `init_boot` ramdisks via `magiskboot`.
- **Built-In Safety Guards & Recovery Fixes:**
  - Defaults to **Build Only (Safe)** first so you can inspect `output/super_rw.img` before flashing (or enable **Direct Flash** with an explicit confirmation gate).
  - Automatically unmounts Recovery-mounted logical partitions (`/system_root`, `/vendor`, `/product`, ...) before writing to `super`.
  - Uses `/sbin/sh` / `/system/bin/sh` wrapper shebangs instead of `/usr/bin/env sh` so bundled tools execute reliably in TWRP, OrangeFox, and AERA Recovery.
  - Automatic `super_backup.img` creation + 1-tap **Restore Original `super` Backup** + integrated **`ANF` Filemanager**.

---

## Zero-Bloat CI Magic (`Miustone/aroma-next-action@v1`)

Notice there are **zero ~6 MB `ANI` binaries, zero fonts, and zero theme PNGs committed to this repository!**

```text
  ANI-DFE-RO2RW Repo (Script + arm64/arm32 Tools)   Miustone/AROMA-Next-Installer (Release)
  ├─ dfe_ro2rw.sh + bin/{arm64,arm32}/*.tar.gz       ├─ arm64-v8a & armeabi-v7a ANI+ANF binaries
  ├─ META-INF/.../aroma-config + dfe-{probe,sum}.sh  ├─ AMOLED Modern + 7 Classic Themes
  └─ META-INF/.../update-binary-installer            ├─ 17 Material 3 Icons + 7 SIL OFL Fonts
                         │                           └─ update-binary & updater-script
                         └─────────────┬─────────────┘
                                       ▼
                  [ Miustone/aroma-next-action@v1 (template: installer) ]
                   + Automated Verification Suite (tests/test_dfe_ro2rw.py)
                                       │
                                       ▼
                     dist/ANI-DFE-RO2RW.zip  (Ready to flash in Recovery!)
```

### Building & Testing Locally
```bash
# Build dist/ANI-DFE-RO2RW.zip (auto-fetches & caches ANI into .aroma-cache/, omits x86_64 archive)
python3 build.py

# Run 4-stage automated verification suite (ZIP audit, Edify parser, POSIX sh -n, mock Recovery probe)
python3 tests/test_dfe_ro2rw.py
```

---

## CLI, Termux & Linux Image Mode

100% of upstream `dfe_ro2rw.sh` interactive CLI & off-device Linux image-file functionality is preserved untouched:

```bash
# Interactive root shell on Android:
su -c 'sh dfe_ro2rw.sh'

# Off-device Linux / Termux image-file mode:
sh dfe_ro2rw.sh /path/to/super.img
```

### Environment Variable Overrides (Non-Interactive & Automation)

| Variable | Effect |
| :--- | :--- |
| `SUPERRW_TMPDIR` | Workspace root (e.g. `/data/local/tmp/superrw`, `/sdcard/superrw`) |
| `SUPERRW_SUPER_IMG` | Work on a dumped `super.img` file instead of `/dev/block/.../super` |
| `SUPERRW_SUPER_BLOCK` | Explicit `super` block device path |
| `SUPERRW_NONINTERACTIVE=1` | Skip interactive terminal prompts (used by `ANI` & CI automation) |
| `SUPERRW_ACTION` | `1`=DFE only, `2`=RO2RW only, `3`=DFE+RO2RW, `4`=Flash RW image, `5`=Restore backup |
| `SUPERRW_SKIP_BACKUP` | `1` to skip creating `super_backup.img` (default `0`) |
| `SUPERRW_OVERWRITE_BACKUP` | `1` to overwrite an existing `super_backup.img` (default `0`) |
| `SUPERRW_AUTO_FLASH` | `1` to flash `output/super_rw.img` automatically after conversion (requires `SUPERRW_CONFIRM_FLASH=1`) |
| `SUPERRW_EXTRA_MB` | Extra free EXT4 headroom in MB per converted partition (e.g. `64`, auto-shrunk if needed) |

---

## Credits & Licenses

- **Core `dfe_ro2rw.sh` Engine & Binaries:** **[1ndevelopment](https://github.com/1ndevelopment/dfe_ro2rw)** (Jacy Kincade — MIT License) — referencing DFE-NEO v2, SystemRW (`lebigmac1`), RO2RW & SuperRW.
- **AROMA-Next-Installer (`ANI`), Filemanager (`ANF`), Recovery Integration & `aroma-next-action`:** **[Miustone](https://github.com/Miustone/AROMA-Next-Installer)** (MIT / Apache License 2.0, based on 2013 Ahmad Amarullah `amarullz`).
