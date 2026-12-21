#!/usr/bin/env bash
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "Usage: $0 <filepath>"
  exit 1
fi

FILEPATH="$1"
if [ ! -f "$FILEPATH" ]; then
  echo "File not found: $FILEPATH"
  exit 1
fi

curl -fsS -F "file=@${FILEPATH}" http://localhost:7272/files
echo