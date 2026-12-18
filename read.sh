#!/bin/bash
set -e

if [ -z "$1" ]; then
    echo "Usage: ./read.sh <filename>"
    exit 1
fi

name=$(basename "$1")
mkdir -p downloads

curl -f -o "downloads/$name" --variable "file=$name" \
    --expand-url "http://localhost:7272/files/{{file:url}}"
