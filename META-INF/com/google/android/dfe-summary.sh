#!/sbin/sh
# DFE + RO2RW ANI — Build resolved run.env & human-readable summary.txt for Review screen

AROMA_TMP="${AROMA_TMP:-/tmp/aroma}"
mkdir -p "$AROMA_TMP"

rprop() {
  local f="$AROMA_TMP/$1" k="$2" d="$3" v=""
  [ -f "$f" ] && v="$(sed -n "s/^${k}=//p" "$f" 2>/dev/null | head -n1 | tr -d '\r')"
  [ -n "$v" ] && echo "$v" || echo "$d"
}

ACT_UI="$(rprop "action.prop" "selected" "1")"
WS_SEL="$(rprop "workspace.prop" "selected.1" "1")"
EXT_SD="$(rprop "probe.prop" "ext_sd" "")"

# Map UI menubox selection -> dfe_ro2rw.sh SUPERRW_ACTION (1=DFE, 2=RO2RW, 3=DFE+RO2RW, 4=Flash RW, 5=Restore)
ACTION_NUM="2"
ACTION_NAME="RO2RW Only (Convert super -> RW EXT4)"
IS_CONV=1
IS_DANGER=0

case "$ACT_UI" in
  1) ACTION_NUM="2"; ACTION_NAME="RO2RW Only (Convert super -> RW EXT4)"; IS_CONV=1 ;;
  2) ACTION_NUM="3"; ACTION_NAME="DFE + RO2RW (Disable Encryption + RW)"; IS_CONV=1; IS_DANGER=1 ;;
  3) ACTION_NUM="1"; ACTION_NAME="DFE Only (Disable Force Encryption)";   IS_CONV=0; IS_DANGER=1 ;;
  4) ACTION_NUM="4"; ACTION_NAME="Flash Existing RW super_rw.img";        IS_CONV=0; IS_DANGER=1 ;;
  5) ACTION_NUM="5"; ACTION_NAME="Restore Original super_backup.img";     IS_CONV=0; IS_DANGER=1 ;;
esac

# Resolve workspace path
WORKSPACE="/data/local/tmp/superrw"
WS_LABEL="Internal /data (/data/local/tmp/superrw)"
case "$WS_SEL" in
  2) WORKSPACE="/sdcard/superrw"; WS_LABEL="Internal Storage (/sdcard/superrw)" ;;
  3) if [ -n "$EXT_SD" ]; then WORKSPACE="${EXT_SD}/superrw"; WS_LABEL="External MicroSD (${EXT_SD}/superrw)"; fi ;;
esac

# Resolve conversion options (from options.prop & headroom.prop)
FLASH_MODE="$(rprop "options.prop" "flash_mode" "build_only")"
KEEP_BAK="$(rprop "options.prop" "create_backup" "1")"
OVER_BAK="$(rprop "options.prop" "overwrite_backup" "0")"
EXTRA_MB="$(rprop "headroom.prop" "extra_mb" "64")"

AUTO_FLASH="0"
CONFIRM_FLASH="0"
SKIP_BACKUP="0"
[ "$KEEP_BAK" != "1" ] && SKIP_BACKUP="1"

if [ "$IS_CONV" = "1" ]; then
  if [ "$FLASH_MODE" = "direct_flash" ]; then
    AUTO_FLASH="1"
    CONFIRM_FLASH="1"
    IS_DANGER=1
    FLASH_DESC="Direct Flash to super after build (LIVE WRITE!)"
  else
    FLASH_DESC="Build Only (Safe — saves output/super_rw.img without overwriting super)"
  fi
else
  EXTRA_MB="0"
  if [ "$ACTION_NUM" = "4" ] || [ "$ACTION_NUM" = "5" ]; then
    CONFIRM_FLASH="1"
    FLASH_DESC="Direct Write to super block device (LIVE WRITE!)"
  else
    FLASH_DESC="Live fstab + boot/vendor_boot/init_boot ramdisk DFE patch"
  fi
fi

DEV="$(rprop "probe.prop" "device_info" "Android Device")"
SLOT="$(rprop "probe.prop" "slot" "A-only")"
SDEV="$(rprop "probe.prop" "super_dev" "Unknown")"
SGB="$(rprop "probe.prop" "super_gb" "0.0")"

cat > "$AROMA_TMP/run.env" <<EOF
SUPERRW_ANDROID=1
SUPERRW_NONINTERACTIVE=1
SUPERRW_TMPDIR=$WORKSPACE
SUPERRW_ACTION=$ACTION_NUM
SUPERRW_SKIP_BACKUP=$SKIP_BACKUP
SUPERRW_OVERWRITE_BACKUP=$OVER_BAK
SUPERRW_AUTO_FLASH=$AUTO_FLASH
SUPERRW_CONFIRM_FLASH=$CONFIRM_FLASH
SUPERRW_EXTRA_MB=$EXTRA_MB
EOF

cat > "$AROMA_TMP/summary.prop" <<EOF
action_num=$ACTION_NUM
action_name=$ACTION_NAME
workspace=$WORKSPACE
is_danger=$IS_DANGER
auto_flash=$AUTO_FLASH
extra_mb=$EXTRA_MB
EOF

EXTRA_LINE=""
if [ "$IS_CONV" = "1" ]; then
  BAK_TXT="Enabled (super_backup.img)"
  [ "$SKIP_BACKUP" = "1" ] && BAK_TXT="Skipped"
  EXTRA_LINE="Backup: ${BAK_TXT}\nExtra RW Headroom: +${EXTRA_MB} MB / partition (auto-shrunk if needed)\n"
fi

printf '%b' "Operation: ${ACTION_NAME}\nDevice: ${DEV}\nActive Slot: ${SLOT}\nSuper Device: ${SDEV} (${SGB} GB)\nWorkspace: ${WS_LABEL}\nMode: ${FLASH_DESC}\n${EXTRA_LINE}\nOutput & Logs:\n  • Log:    ${WORKSPACE}/dfe_ro2rw.log\n  • RW IMG: ${WORKSPACE}/output/super_rw.img\n  • Backup: ${WORKSPACE}/backup/super_backup.img\n\nNote: If your device enforces AVB / dm-verity, disable verification on vbmeta:\n  fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img\n" > "$AROMA_TMP/summary.txt"
exit 0
