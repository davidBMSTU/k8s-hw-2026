#!/usr/bin/env bash
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "Usage: $0 <filename>"
  exit 1
fi

FILENAME="$(basename "$1")"
OUT_FILE="downloaded_${FILENAME}"

curl -fsS -o "$OUT_FILE" "http://localhost:7272/files/${FILENAME}"
echo "Saved to ${OUT_FILE}"