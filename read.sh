#!/bin/bash
if [ -z "$1" ]; then
  echo "Usage: ./read.sh <filename>"
  exit 1
fi

curl -s -f -o "$1" "http://localhost:7272/notes/get/$1"
echo "File '$1' downloaded"
