#!/bin/bash
set -eu

name=${1##*/}
curl -fsS --url-query "name=$name" http://localhost:7272/ -o "$name.download"
