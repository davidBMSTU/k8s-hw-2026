#!/bin/bash
set -eu

curl -fsS --url-query "name=${1##*/}" --data-binary "@$1" http://localhost:7272/
