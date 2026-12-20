#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
  echo "Использование: ./write.sh <путь к файлу>" >&2
  exit 1
fi

curl --fail-with-body --silent --show-error \
  -X POST -F "file=@$1" http://localhost:7272/files
