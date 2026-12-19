#!/usr/bin/env bash
file="$1"
if curl -F "file=@$file" http://localhost:7272/files then
    echo "Файл загружен: $file"
else
    echo "Не удалось загрузить файл: $file" >&2
    exit 1
fi
