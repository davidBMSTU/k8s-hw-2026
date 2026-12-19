#!/bin/bash
set -e

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <filename>"
    exit 1
fi

curl -fsS -X POST \
    -F "file=@$1" \
    http://localhost:7272/upload

echo
