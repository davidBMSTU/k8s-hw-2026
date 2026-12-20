#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

if [[ $# -ne 1 || -z $1 || $1 == */* || $1 == . || $1 == .. ]]; then
    printf 'Usage: %s <filename>\n' "$0" >&2
    exit 2
fi

filename=$1
# Encode the same URL path segment as write.sh.
encoded=''
for ((index = 0; index < ${#filename}; index++)); do
    char=${filename:index:1}
    case "$char" in
        [a-zA-Z0-9._~-]) encoded+="$char" ;;
        *) printf -v byte '%%%02X' "'$char"; encoded+="$byte" ;;
    esac
done

# Write the downloaded bytes to stdout so the caller can pick a destination.
curl -fsS --noproxy '*' --connect-timeout 5 "http://localhost:7272/files/$encoded"
