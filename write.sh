#!/bin/bash
if [ -z "$1" ]; then
  echo "Usage: ./write.sh <file_path>"
  exit 1
fi

curl -s -F "note=@$1" http://localhost:7272/notes/upload
echo ""
