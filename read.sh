#!/usr/bin/env bash
# usage: ./read.sh <filename>
set -euo pipefail

NAME="${1:?usage: $0 <filename>}"

mkdir -p downloads
curl -sSf -G --data-urlencode "name=$NAME" -o "downloads/$NAME" http://localhost:7272/labs
echo "saved to downloads/$NAME"
