#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 1 || ! -f $1 || ! -r $1 ]]; then
    echo "Usage: $0 <readable-file>" >&2
    exit 1
fi
file=$1
name=${file##*/}
# Percent-encode UTF-8 bytes for the query string without additional tools.
urlencode() {
    local LC_ALL=C value=$1 result='' char hex i
    for ((i=0; i<${#value}; i++)); do
        char=${value:i:1}
        case "$char" in
            [a-zA-Z0-9.~_-]) result+=$char ;;
            *) printf -v hex '%%%02X' "'$char"; result+=$hex ;;
        esac
    done
    printf '%s' "$result"
}
base=${SERVER_URL:-http://localhost:7272}
curl --fail --silent --show-error --max-time 120 \
    --header 'Content-Type: application/octet-stream' \
    --data-binary "@$file" "${base%/}/files?name=$(urlencode "$name")"
printf '\n'
