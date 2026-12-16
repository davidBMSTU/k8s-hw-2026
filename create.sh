#!/bin/bash

docker run -d --name registry --restart=always -p 5000:5000 registry:2
docker build -t localhost:5000/http-server:latest server_image
docker push localhost:5000/http-server:latest
docker save localhost:5000/http-server:latest | k3s ctr -n k8s.io images import -
kubectl apply -f k8s/
