#!/usr/bin/env bash
# Flash the kShimC boot image. The partition comes from SHENG_BOOT_PART.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
DEV="${KSHIM_DEVICE:-sheng}"
case "$DEV" in
  ''|*[!A-Za-z0-9_-]*) echo "invalid KSHIM_DEVICE: $DEV" >&2; exit 1 ;;
esac
[ -f "$ROOT/config/${DEV}.env" ] || { echo "missing $ROOT/config/${DEV}.env" >&2; exit 1; }
source "$ROOT/config/${DEV}.env"

image="$ROOT/out/${SHENG_BOOT_PART:-boot_a}.img"; assume_yes=0; no_reboot=0
part="${SHENG_BOOT_PART:-boot_a}"
while [ $# -gt 0 ]; do
  case "$1" in
    --image) image=$2; shift 2 ;;
    -y|--yes) assume_yes=1; shift ;;
    --no-reboot) no_reboot=1; shift ;;
    -h|--help) echo "usage: $0 [--image FILE] [-y] [--no-reboot]"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 1 ;;
  esac
done
[ -f "$image" ] || { echo "missing image: $image" >&2; exit 1; }

command -v fastboot >/dev/null || { echo "fastboot not found" >&2; exit 1; }
fastboot devices | grep -q . || { echo "no fastboot device; reboot to bootloader first" >&2; exit 1; }

case "$part" in
  boot_a|boot_b) ;;
  *) echo "SHENG_BOOT_PART must be boot_a or boot_b, not '$part'" >&2; exit 1 ;;
esac
size=$(stat -c %s "$image")
if [ "$size" -gt $((SHENG_BOOT_PARTITION_SIZE - 65536)) ]; then
  echo "image too large: $size bytes" >&2; exit 1
fi

if [ "$assume_yes" -ne 1 ]; then
  read -r -p "flash $image ($size bytes) to $part? [y/N] " ans
  case "$ans" in y|Y|yes|YES) ;; *) echo "aborted"; exit 1 ;; esac
fi

fastboot flash "$part" "$image"
if [ "$no_reboot" -eq 0 ]; then fastboot reboot; fi
