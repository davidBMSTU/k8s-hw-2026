sudo docker run -d --name registry --restart unless-stopped -p 127.0.0.1:5000:5000 -v registry-data:/var/lib/registry registry:3

sudo docker build -t localhost:5000/app:1.0 ./server_image
sudo docker push localhost:5000/app:1.0

sudo k3s kubectl apply -f k8s/app.yaml
sudo k3s kubectl apply -f k8s/minio.yaml
