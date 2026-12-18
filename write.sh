#!/bin/bash
set -e

if [ ! -f "$1" ]; then
    echo "Usage: ./write.sh <file>"
    exit 1
fi

curl -f -X POST -T "$1" http://localhost:7272/files/
