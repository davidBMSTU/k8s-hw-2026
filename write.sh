#!/usr/bin/env bash
# usage: ./write.sh <filename>
set -euo pipefail

FILE="${1:?usage: $0 <filename>}"

curl -sSf -F "file=@$FILE" http://localhost:7272/labs
echo
