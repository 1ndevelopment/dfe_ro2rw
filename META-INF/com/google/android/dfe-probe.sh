#!/sbin/sh
# DFE + RO2RW ANI — Live Hardware, Super Partition, Slot & Free Space Pre-Flight Probe
# Supports DFE_ROOT_PREFIX for offline automated testing.

AROMA_TMP="${AROMA_TMP:-/tmp/aroma}"
ROOT_PFX="${DFE_ROOT_PREFIX:-}"
mkdir -p "$AROMA_TMP"

# Mount /data and /vendor RO in Recovery if needed
if [ -z "$ROOT_PFX" ]; then
  if [ -d /data ] && ! grep -q " /data " /proc/mounts 2>/dev/null; then
    mount /data >/dev/null 2>&1 || true
  fi
  if [ -d /vendor ] && ! grep -q " /vendor " /proc/mounts 2>/dev/null; then
    mount -o ro /vendor >/dev/null 2>&1 || true
  fi
fi

# Detect Device Model & Android Release
MODEL=""
REL=""
if [ -z "$ROOT_PFX" ]; then
  MODEL="$(getprop ro.product.model 2>/dev/null)"
  [ -z "$MODEL" ] && MODEL="$(getprop ro.product.vendor.model 2>/dev/null)"
  REL="$(getprop ro.build.version.release 2>/dev/null)"
fi
for bp in "${ROOT_PFX}/vendor/build.prop" "${ROOT_PFX}/system_root/system/build.prop" "${ROOT_PFX}/system/build.prop"; do
  if [ -f "$bp" ]; then
    [ -z "$MODEL" ] && MODEL="$(sed -n 's/^ro\.product\.vendor\.model=//p' "$bp" | head -n1 | tr -d '\r')"
    [ -z "$MODEL" ] && MODEL="$(sed -n 's/^ro\.product\.model=//p' "$bp" | head -n1 | tr -d '\r')"
    [ -z "$REL" ]   && REL="$(sed -n 's/^ro\.build\.version\.release=//p' "$bp" | head -n1 | tr -d '\r')"
  fi
done
[ -z "$MODEL" ] && MODEL="Android Device"
[ -z "$REL" ]   && REL="10+"

# Active Slot
SLOT="A-only"
if [ -z "$ROOT_PFX" ]; then
  SRAW="$(getprop ro.boot.slot_suffix 2>/dev/null)"
  [ -z "$SRAW" ] && SRAW="$(sed -n 's/.*androidboot\.slot_suffix=\([^ ]*\).*/\1/p' /proc/cmdline 2>/dev/null)"
  case "$SRAW" in
    _a) SLOT="Slot A (_a)" ;;
    _b) SLOT="Slot B (_b)" ;;
  esac
fi

# Detect super block device & size
SUPER_OK=0
SUPER_DEV="Not Found (Non-Dynamic Device?)"
SUPER_GB="0.0"
if [ -n "$ROOT_PFX" ] && [ -f "${ROOT_PFX}/mock_super.info" ]; then
  SUPER_OK=1
  SUPER_DEV="$(sed -n 's/^dev=//p' "${ROOT_PFX}/mock_super.info" | head -n1 | tr -d '\r')"
  SUPER_GB="$(sed -n 's/^gb=//p' "${ROOT_PFX}/mock_super.info" | head -n1 | tr -d '\r')"
else
  for dev in /dev/block/by-name/super /dev/block/bootdevice/by-name/super /dev/block/platform/*/by-name/super; do
    if [ -b "$dev" ]; then
      SUPER_OK=1
      SUPER_DEV="$(readlink -f "$dev" 2>/dev/null || echo "$dev")"
      SBYTES="$(blockdev --getsize64 "$SUPER_DEV" 2>/dev/null || echo 0)"
      if [ "$SBYTES" -gt 0 ] 2>/dev/null; then
        S_TENTHS="$(awk -v b="$SBYTES" 'BEGIN{printf "%.0f", (b*10)/(1024*1024*1024)}')"
        SUPER_GB="$((S_TENTHS / 10)).$((S_TENTHS % 10))"
      fi
      break
    fi
  done
fi

# Free space helper (returns GB like 98.4 or "N/A")
free_gb_of() {
  local dir="$1" kb tenths
  if [ ! -d "$dir" ]; then
    echo "N/A"
    return
  fi
  kb="$(df -k "$dir" 2>/dev/null | awk 'NR==2 {print $4}')"
  if [ -z "$kb" ] || ! [ "$kb" -ge 0 ] 2>/dev/null; then
    echo "N/A"
    return
  fi
  tenths="$(( (kb * 10) / 1048576 ))"
  echo "$((tenths / 10)).$((tenths % 10))"
}

DATA_FREE="$(free_gb_of "${ROOT_PFX}/data")"
SDCARD_FREE="$(free_gb_of "${ROOT_PFX}/sdcard")"
[ "$SDCARD_FREE" = "N/A" ] && SDCARD_FREE="$(free_gb_of "${ROOT_PFX}/data/media/0")"

# External MicroSD detection
EXT_SD=""
EXT_FREE="N/A"
HAS_EXT_SD=0
if [ -z "$ROOT_PFX" ]; then
  for cand in /external_sd /external_sdcard /storage/*-* /mnt/media_rw/*-*; do
    if [ -d "$cand" ] && grep -q " $cand " /proc/mounts 2>/dev/null; then
      EXT_SD="$cand"
      EXT_FREE="$(free_gb_of "$EXT_SD")"
      HAS_EXT_SD=1
      break
    fi
  done
fi

# Detect existing backup or previously built super_rw.img across standard workspaces
HAS_BACKUP=0
BACKUP_LOC=""
HAS_RW_IMG=0
RW_IMG_LOC=""
for ws in "${ROOT_PFX}/data/local/tmp/superrw" "${ROOT_PFX}/sdcard/superrw" "${EXT_SD:+${EXT_SD}/superrw}"; do
  [ -n "$ws" ] || continue
  if [ "$HAS_BACKUP" = "0" ] && [ -f "$ws/backup/super_backup.img" ]; then
    HAS_BACKUP=1
    BACKUP_LOC="${ws#${ROOT_PFX}}/backup/super_backup.img"
  fi
  if [ "$HAS_RW_IMG" = "0" ] && [ -f "$ws/output/super_rw.img" ]; then
    HAS_RW_IMG=1
    RW_IMG_LOC="${ws#${ROOT_PFX}}/output/super_rw.img"
  fi
done

ARCH="$(uname -m 2>/dev/null || echo aarch64)"

cat > "$AROMA_TMP/probe.prop" <<EOF
device_info=$MODEL (Android $REL • $ARCH)
slot=$SLOT
super_ok=$SUPER_OK
super_dev=$SUPER_DEV
super_gb=$SUPER_GB
data_free=$DATA_FREE
sdcard_free=$SDCARD_FREE
has_ext_sd=$HAS_EXT_SD
ext_sd=$EXT_SD
ext_free=$EXT_FREE
has_backup=$HAS_BACKUP
backup_loc=$BACKUP_LOC
has_rw_img=$HAS_RW_IMG
rw_img_loc=$RW_IMG_LOC
EOF
exit 0
