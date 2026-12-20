#!/usr/bin/env bash
set -euo pipefail

filename=$(basename "$1")

curl -fsS -X POST \
    --data-binary "@$1" \
    "http://localhost:7272/files/$filename"