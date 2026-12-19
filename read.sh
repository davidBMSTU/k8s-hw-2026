#!/bin/bash
set -e

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <filename>"
    exit 1
fi

curl -fsS \
    "http://localhost:7272/download/$1" \
    -o "downloaded_$1"

