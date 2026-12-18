#!/bin/bash
set -e

if [ $# -ne 1 ]; then
    echo "Usage: $0 <filename>"
    exit 1
fi

NAME="$1"

mkdir -p downloads
curl --fail --show-error --silent \
    "http://localhost:7272/images/$NAME" \
    --output "downloads/$NAME"

echo "Saved to downloads/$NAME"
