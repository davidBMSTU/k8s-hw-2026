#!/usr/bin/env bash
name=$(basename "$1")
curl -fsS -X POST --upload-file "$1" --variable "name=$name" \
  --expand-url 'http://localhost:7272/files/{{name:url}}'
