#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <filename-in-storage>" >&2
  exit 2
fi

FILENAME="$1"
BASE_URL="${BASE_URL:-http://localhost:7272}"
DOWNLOAD_DIR="${DOWNLOAD_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/downloads}"

command -v python3 >/dev/null 2>&1 || {
  echo "ERROR: python3 is required to URL-encode the filename" >&2
  exit 1
}

ENCODED_NAME="$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$FILENAME")"
OUTPUT_NAME="$(basename -- "$FILENAME")"
mkdir -p "$DOWNLOAD_DIR"
OUTPUT_PATH="${DOWNLOAD_DIR}/${OUTPUT_NAME}"

curl --fail --location --show-error --silent \
  "${BASE_URL}/api/files/${ENCODED_NAME}" \
  --output "$OUTPUT_PATH"

echo "Downloaded: ${OUTPUT_PATH}"
