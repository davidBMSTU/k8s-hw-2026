#!/usr/bin/env bash

curl -fsS "${BASE_URL:-http://localhost:7272}/files/$1"
