#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 1 || -z $1 || $1 == . || $1 == .. || $1 == */* || $1 == *\\* ]]; then
    echo "Usage: $0 <filename> (not a path)" >&2
    exit 1
fi
name=$1
base=${SERVER_URL:-http://localhost:7272}
mkdir -p downloads
# Save to a temporary file first; failed GETs never overwrite a local file.
tmp=$(mktemp downloads/.download.XXXXXX)
trap 'rm -f -- "$tmp"' EXIT
curl --fail --silent --show-error --max-time 120 --get \
    --data-urlencode "name=$name" --output "$tmp" "${base%/}/files"
mv -fT -- "$tmp" "downloads/$name"
printf 'Downloaded: downloads/%s\n' "$name"
