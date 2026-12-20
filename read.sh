#!/usr/bin/env bash
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: $0 <filename>"; exit 1; }
curl -fsS -o "downloaded_$1" "http://localhost:7272/files/$1"
echo "saved as downloaded_$1"