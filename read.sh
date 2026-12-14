#!/usr/bin/env bash
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: $0 <filename>" >&2; exit 1; }
mkdir -p downloads
name="$(basename "$1")"
curl -sS -f -o "downloads/$name" "http://localhost:7272/files/$name"
echo "saved to downloads/$name"
