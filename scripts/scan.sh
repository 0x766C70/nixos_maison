#!/bin/sh

set -eu

usage() {
  echo "Usage: $0 <scan_name>" >&2
  exit 1
}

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
PNG_OUTPUT_FILE="${OUTPUT_DIR}/${SCAN_NAME}_${DATE}.png"
JPG_OUTPUT_FILE="${OUTPUT_DIR}/${SCAN_NAME}_${DATE}.jpg"
JPEG_QUALITY="${JPEG_QUALITY:-85}"

mkdir -p "$OUTPUT_DIR"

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

scanimage --format=png --resolution=300 --mode Color > "$TMP_PNG"
"$IMAGE_CONVERTER" "$TMP_PNG" -strip -quality "$JPEG_QUALITY" "$TMP_JPG"

mv "$TMP_PNG" "$PNG_OUTPUT_FILE"
mv "$TMP_JPG" "$JPG_OUTPUT_FILE"

chown syncthing:syncthing "$PNG_OUTPUT_FILE" "$JPG_OUTPUT_FILE"
chmod 775 "$PNG_OUTPUT_FILE" "$JPG_OUTPUT_FILE"

trap - EXIT INT TERM

echo "Scan complete:"
echo "PNG: $PNG_OUTPUT_FILE"
echo "JPG: $JPG_OUTPUT_FILE"
