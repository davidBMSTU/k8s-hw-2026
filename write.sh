#!/usr/bin/env bash
set -euo pipefail
[ $# -eq 1 ] && [ -f "$1" ] || { echo "usage: $0 <path/to/file>" >&2; exit 1; }
curl -sS -f -X POST --data-binary @"$1" "http://localhost:7272/files/$(basename "$1")"
