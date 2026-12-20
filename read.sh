#!/usr/bin/env bash
set -euo pipefail

curl -fsS \
    "http://localhost:7272/files/$1" \
    -o "downloaded_$1"