`lab-server` is a small archive for lab works. After a class I upload the files of the lab (eNSP stand, report) so they are not lost, and before the defence I download them by file name.

### API
* `POST /labs`: form field `file`, saves the file to the `labs` bucket in MinIO. A file with the same name is replaced.
* `GET /labs?name=<filename>`: returns the file, or 404 if it was not uploaded.

### How to Check
Requires Docker and K3s, `docker` and `kubectl` must work without sudo.

```bash
./create.sh
./write.sh lab7.zip
./stop_minio.sh
./read.sh lab7.zip
cmp lab7.zip downloads/lab7.zip
```

* Port 7272 is outside the default NodePort range, so on the first run `create.sh` adds `service-node-port-range: 7272-32767` to the K3s config and restarts K3s with sudo.
* `minio/minio` was deleted from Docker Hub, so the StatefulSet uses `rancher/mirrored-minio-minio`, Rancher's mirror of the official image.
* MinIO web GUI: `http://localhost:30901`, user `minio`, password `minio12345`.
