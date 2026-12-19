#!/bin/bash
set -e

FILENAME="$1"
curl -s -o "downloaded_$FILENAME" "http://localhost:7272/$FILENAME"
