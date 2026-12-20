#!/usr/bin/env bash

kubectl -n p03 delete pod minio-0 --wait=false
