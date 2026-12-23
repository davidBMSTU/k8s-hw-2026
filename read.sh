#!/usr/bin/env bash
set -eu

if [ "$#" -ne 1 ] || [ -z "$1" ]; then
    echo "Использование: ./read.sh <имя файла>" >&2
    exit 1
fi

name=$(basename -- "$1")
mkdir -p downloads
tmp=$(mktemp downloads/.download-XXXXXX)
trap 'rm -f -- "$tmp"' EXIT

curl -fsSG --data-urlencode "name=$name" http://localhost:7272/files -o "$tmp"
mv -T -- "$tmp" "downloads/$name"
echo "Файл сохранён: downloads/$name"
