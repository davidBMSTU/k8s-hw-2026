#!/bin/bash

curl -X POST http://localhost:7272/"$1" --data-binary @"$1"
