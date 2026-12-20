#!/usr/bin/env bash

curl -fsS -H 'Content-Type: application/octet-stream' --data-binary "@$1" \
    "${BASE_URL:-http://localhost:7272}/files/$(basename -- "$1")"
