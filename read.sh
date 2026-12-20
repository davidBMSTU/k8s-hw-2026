#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || -z "$1" || "$1" == */* || "$1" == "." || "$1" == ".." ]]; then
    echo "Использование: ./read.sh <имя файла>" >&2
    exit 1
fi

mkdir -p downloads
temp=$(mktemp downloads/.note.XXXXXX)
trap 'rm -f -- "$temp"' EXIT
curl -fsS --get --data-urlencode "name=$1" http://localhost:7272/notes -o "$temp"
mv -- "$temp" "downloads/$1"
echo "Скачан downloads/$1"
