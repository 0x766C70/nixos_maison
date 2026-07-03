#!/bin/sh

set -eu

usage() {
  echo "Usage: $0 [-hd | -f] <scan_name>" >&2
  echo "  (no flag)  Standard scan: JPG at 300 dpi, quality 85" >&2
  echo "  -hd        High-definition scan: PNG + JPG at 300 dpi, quality 85" >&2
  echo "  -f         Fast scan: JPG at 150 dpi, quality 60 (smaller file)" >&2
  exit 1
}

MODE="standard"

# Parse optional flag
case "${1:-}" in
  -hd)
    MODE="hd"
    shift
    ;;
  -f)
    MODE="fast"
    shift
    ;;
  -*)
    usage
    ;;
esac

if [ $# -ne 1 ] || [ -z "$1" ]; then
  usage
fi

SCAN_NAME="$1"
case "$SCAN_NAME" in
  */*)
    echo "Error: scan_name must not contain '/'." >&2
    exit 1
    ;;
esac

DATE=$(date +"%Y%m%d_%H%M%S")
OUTPUT_DIR="${OUTPUT_DIR:-/mnt/data/documents_mifa/tmp}"
JPG_OUTPUT_FILE="${OUTPUT_DIR}/${SCAN_NAME}_${DATE}.jpg"

# Mode-specific settings
if [ "$MODE" = "fast" ]; then
  RESOLUTION=150
  JPEG_QUALITY="${JPEG_QUALITY:-60}"
else
  RESOLUTION=300
  JPEG_QUALITY="${JPEG_QUALITY:-85}"
fi

#mkdir -p "$OUTPUT_DIR"

if command -v magick >/dev/null 2>&1; then
  IMAGE_CONVERTER="magick"
elif command -v convert >/dev/null 2>&1; then
  IMAGE_CONVERTER="convert"
else
  echo "Error: ImageMagick is required to generate JPEG output." >&2
  exit 1
fi

TMP_PNG=$(mktemp "${OUTPUT_DIR}/.${SCAN_NAME}_${DATE}_XXXXXX.png")
TMP_JPG=$(mktemp "${OUTPUT_DIR}/.${SCAN_NAME}_${DATE}_XXXXXX.jpg")

cleanup() {
  rm -f "$TMP_PNG" "$TMP_JPG"
}

trap cleanup EXIT INT TERM

scanimage --format=png --resolution="$RESOLUTION" --mode Color > "$TMP_PNG"
"$IMAGE_CONVERTER" "$TMP_PNG" -strip -quality "$JPEG_QUALITY" "$TMP_JPG"

# Keep the PNG only in HD mode
if [ "$MODE" = "hd" ]; then
  PNG_OUTPUT_FILE="${OUTPUT_DIR}/${SCAN_NAME}_${DATE}.png"
  mv "$TMP_PNG" "$PNG_OUTPUT_FILE"
  chown syncthing:syncthing "$PNG_OUTPUT_FILE"
  chmod 775 "$PNG_OUTPUT_FILE"
fi

mv "$TMP_JPG" "$JPG_OUTPUT_FILE"
chown syncthing:syncthing "$JPG_OUTPUT_FILE"
chmod 775 "$JPG_OUTPUT_FILE"

trap - EXIT INT TERM

echo "Scan complete:"
[ "$MODE" = "hd" ] && echo "PNG: $PNG_OUTPUT_FILE"
echo "JPG: $JPG_OUTPUT_FILE"
