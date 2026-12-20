#!/usr/bin/env bash
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: $0 <path to file>"; exit 1; }
curl -fsS -X POST -F "file=@$1" http://localhost:7272/files
echo