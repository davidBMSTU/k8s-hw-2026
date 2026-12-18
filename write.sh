#!/bin/bash
set -e

if [ $# -ne 1 ]; then
    echo "Usage: $0 <filename>"
    exit 1
fi

FILE="$1"
NAME=$(basename "$FILE")

curl --fail --show-error --silent \
    -X POST \
    -H "Content-Type: application/octet-stream" \
    --data-binary "@$FILE" \
    "http://localhost:7272/images/$NAME"
echo
