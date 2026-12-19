#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then
  echo "Usage: ./read.sh <filename> [output]" >&2
  exit 1
fi

NAME="$(basename "$1")"
OUT="${2:-downloaded_${NAME}}"

curl -fsS -G --data-urlencode "name=${NAME}" -o "$OUT" http://localhost:7272/reports
echo "Saved to $OUT"
