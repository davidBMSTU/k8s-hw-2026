#!/usr/bin/env bash
set -e
# Проверка, что передан путь к существующему файлу
[ -f "$1" ] || { echo "usage: $0 <file>"; exit 1; }

# POST /photos
curl -fsS -F "file=@$1" http://localhost:7272/photos
