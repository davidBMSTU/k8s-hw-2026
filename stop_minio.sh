#!/bin/bash
set -e

kubectl delete pod -l app=minio
