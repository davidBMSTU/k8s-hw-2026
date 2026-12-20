#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

if [[ $# -ne 1 || ! -f $1 || ! -r $1 ]]; then
    printf 'Usage: %s <path-to-a-readable-file>\n' "$0" >&2
    exit 2
fi

filename=${1##*/}
file_path=$1
if [[ $file_path != /* ]]; then
    file_path="./$file_path"
fi

# Encode the basename as one URL path segment, byte by byte.
encoded=''
for ((index = 0; index < ${#filename}; index++)); do
    char=${filename:index:1}
    case "$char" in
        [a-zA-Z0-9._~-]) encoded+="$char" ;;
        *) printf -v byte '%%%02X' "'$char"; encoded+="$byte" ;;
    esac
done

curl -fsS --noproxy '*' --connect-timeout 5 --data-binary "@$file_path" \
    "http://localhost:7272/files/$encoded"
printf '\n'
