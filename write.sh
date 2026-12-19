#!/bin/bash
set -e

FILEPATH="$1"
FILENAME=$(basename "$FILEPATH")

curl -s -X POST --data-binary @"$FILEPATH" "http://localhost:7272/$FILENAME"
