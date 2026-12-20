#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ] || [ -z "$1" ] || [ "$(basename -- "$1")" != "$1" ] || [ "$1" = "." ] || [ "$1" = ".." ]; then
  echo "Использование: ./read.sh <имя файла>" >&2
  exit 1
fi

mkdir -p downloads
result=$(mktemp downloads/.download.XXXXXX)
trap 'rm -f -- "$result"' EXIT
curl --fail --silent --show-error --get \
  --data-urlencode "name=$1" http://localhost:7272/files -o "$result"
mv -- "$result" "downloads/$1"
echo "Файл сохранён: downloads/$1"
