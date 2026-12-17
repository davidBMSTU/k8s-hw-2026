#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path-to-file>" >&2
  exit 2
fi

FILE="$1"
BASE_URL="${BASE_URL:-http://localhost:7272}"

if [[ ! -f "$FILE" ]]; then
  echo "ERROR: file not found: $FILE" >&2
  exit 1
fi

curl --fail --show-error --silent \
  -F "file=@${FILE}" \
  "${BASE_URL}/api/files"
echo
