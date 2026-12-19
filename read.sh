#!/usr/bin/env bash
set -eu
name=$(basename "$1")
mkdir -p downloads
curl -fsSG --data-urlencode "name=$name" http://localhost:7272/files -o "downloads/$name"
echo "Saved to downloads/$name"
