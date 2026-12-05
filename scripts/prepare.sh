#!/usr/bin/env bash
# Extract the stock Android kernel and the Linux payload from boot images.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
DEV="${KSHIM_DEVICE:-sheng}"
case "$DEV" in
  ''|*[!A-Za-z0-9_-]*) echo "invalid KSHIM_DEVICE: $DEV" >&2; exit 1 ;;
esac
[ -f "$ROOT/config/${DEV}.env" ] || { echo "missing $ROOT/config/${DEV}.env" >&2; exit 1; }
source "$ROOT/config/${DEV}.env"

usage() {
  cat <<'USAGE'
usage: scripts/prepare.sh --stock-boot <boot.img> --distro-boot <linux-boot.img> --out <dir>
       scripts/prepare.sh --stock-boot <boot.img> --linux-image <Image> --dtb <dtb> [--initrd <img>] --out <dir>

--stock-boot       stock boot image or partition dump
--distro-boot      community Linux boot image (Image.gz + DTB [+ initrd])
--linux-image      raw ARM64 Image (alternative to --distro-boot)
--dtb              device tree blob (alternative to --distro-boot)
--initrd           optional initrd (alternative to --distro-boot)
--android-dtb      Android DTB published for the base image
--android-ramdisk  Android initrd published for the base image
USAGE
}

stock=""; distro=""; image=""; dtb=""; initrd=""; out=""
android_dtb=""; android_ramdisk=""
while [ $# -gt 0 ]; do
  case "$1" in
    --stock-boot) stock=$2; shift 2 ;;
    --distro-boot) distro=$2; shift 2 ;;
    --linux-image) image=$2; shift 2 ;;
    --dtb) dtb=$2; shift 2 ;;
    --initrd) initrd=$2; shift 2 ;;
    --android-dtb) android_dtb=$2; shift 2 ;;
    --android-ramdisk) android_ramdisk=$2; shift 2 ;;
    --out) out=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 1 ;;
  esac
done

[ -n "$stock" ] && [ -n "$out" ] || { usage >&2; exit 1; }
[ -n "$distro" ] || [ -n "$image" ] || { echo "need --distro-boot or --linux-image" >&2; exit 1; }
mkdir -p "$out"

python3 "$ROOT/packer/extract.py" --stock --boot "$stock" --out "$out" --prefix "$SHENG_STOCK_PREFIX"

if [ -n "$distro" ]; then
  python3 "$ROOT/packer/extract.py" --boot "$distro" --out "$out" --prefix "$SHENG_LINUX_PREFIX"
else
  cp "$image" "$out/$SHENG_LINUX_PREFIX-Image"
  cp "$dtb" "$out/$SHENG_LINUX_PREFIX.dtb"
  if [ -n "$initrd" ]; then cp "$initrd" "$out/$SHENG_LINUX_PREFIX-initrd.img"; fi
fi
if [ -n "$android_dtb" ] || [ -n "$android_ramdisk" ]; then
  [ -n "$android_dtb" ] && [ -n "$android_ramdisk" ] || {
    echo "--android-dtb and --android-ramdisk are used together" >&2; exit 1; }
  cp "$android_dtb" "$out/android.dtb"
  cp "$android_ramdisk" "$out/android-initrd.img"
fi

echo
echo "payload ready in $out:"
ls -l "$out"
