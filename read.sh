#!/usr/bin/env bash
mkdir -p downloads
name=$(basename "$1")
curl -fsS -o "downloads/$name" --variable "name=$name" \
  --expand-url 'http://localhost:7272/files/{{name:url}}'
