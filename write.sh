#!/usr/bin/env bash

if [ "$#" -ne 1 ]; then
    echo "Использование: ./write.sh <путь к файлу>" >&2
    exit 1
fi

file="$1"
if [ ! -f "$file" ] || [ ! -r "$file" ]; then
    echo "Не могу прочитать файл: $file" >&2
    exit 1
fi

if curl -fsS -o /dev/null -F "file=@\"$file\"" http://localhost:7272/files; then
    echo "Файл загружен: $file"
else
    echo "Не удалось загрузить файл: $file" >&2
    exit 1
fi
