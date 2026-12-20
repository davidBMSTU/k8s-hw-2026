#!/usr/bin/env bash
set -e
# Проверяем наличие аргумента
[ -n "$1" ] || { echo "usage: $0 <filename>"; exit 1; }

# Создаём папку
mkdir -p downloaded

# Скачивание файла
curl -fsS -o "downloaded/$1" "http://localhost:7272/photos/$1"
echo "saved downloaded/$1"
