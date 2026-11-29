# Changelog — DFE + RO2RW Universal (AROMA-Next Edition)

## v1.0-ANI — 2026-11-29
- **AROMA-Next-Installer (`ANI`) Touch GUI & `ANF` Recovery Integration:**
  - Added full 60–120Hz **AMOLED Modern Material 3** wizard (`META-INF/com/google/android/aroma-config`) for Custom Recoveries (**TWRP**, **OrangeFox**, **AERA Recovery**, **PitchBlack**) with automatic native C Volume Key fallback (`EXIT 77`).
  - Added live pre-flight probe (`dfe-probe.sh`) displaying Device Model, Active A/B Slot, `super` block device & GB size, live free space on `/data`, `/sdcard`, and external MicroSD, plus existing backup/RW image detection.
  - Added interactive **`slider(...)`** control (`0–512 MB`) for extra RW EXT4 free headroom per converted partition (`SUPERRW_EXTRA_MB`), Safe Build-Only default vs. Direct Flash toggle, explicit confirmation gate before live partition writes, and live streaming progress/logs (`update-binary-installer`).
  - Integrated **AROMA-Next-Filemanager (`ANF`)** directly in the main menu for inspecting logs, partitions, and Bootloop-Saver recovery.
- **Custom Recovery Fixes in `dfe_ro2rw.sh`:**
  - Fixed `IS_ANDROID` detection in Custom Recovery when `/system/build.prop` is unmounted or under `/system_root`.
  - Fixed bundled binary wrapper shebang (`#!/sbin/sh` / `/system/bin/sh` instead of `/usr/bin/env sh`, which is absent in Custom Recoveries).
  - Added clean backwards-compatible non-interactive env-var controls (`SUPERRW_ACTION`, `SUPERRW_AUTO_FLASH`, `SUPERRW_CONFIRM_FLASH`, `SUPERRW_SKIP_BACKUP`, `SUPERRW_OVERWRITE_BACKUP`, `SUPERRW_EXTRA_MB`) and automatic logical partition unmounting prior to `dd` flashing `super`.
- **Zero-Bloat CI Packaging:**
  - Packaged dynamically via [`Miustone/aroma-next-action@v1`](https://github.com/Miustone/aroma-next-action) (`template: installer`, zero ~6 MB `ANI` binaries in Git, `bin/x86_64` excluded from Android ZIP) + 4-stage automated verification suite (`tests/test_dfe_ro2rw.py`).
