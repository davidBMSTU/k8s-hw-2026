import io
import os
from http.server import BaseHTTPRequestHandler, HTTPServer
from minio import Minio

client = Minio(
    os.getenv("MINIO_ENDPOINT", "minio-service:9000"),
    access_key=os.getenv("MINIO_ACCESS_KEY", "minioadmin"),
    secret_key=os.getenv("MINIO_SECRET_KEY", "minioadmin"),
    secure=False
)

BUCKET = "storage"

class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        name = self.path.lstrip("/")
        if not name:
            self.send_response(400)
            self.end_headers()
            return

        size = int(self.headers.get("Content-Length", 0))
        data = self.rfile.read(size)

        if not client.bucket_exists(BUCKET):
            client.make_bucket(BUCKET)

        client.put_object(BUCKET, name, io.BytesIO(data), len(data))

        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok\n")

    def do_GET(self):
        name = self.path.lstrip("/")
        if not name:
            self.send_response(400)
            self.end_headers()
            return

        try:
            resp = client.get_object(BUCKET, name)
            data = resp.read()
            resp.close()
            resp.release_conn()

            self.send_response(200)
            self.end_headers()
            self.wfile.write(data)
        except Exception:
            self.send_response(404)
            self.end_headers()

if __name__ == "__main__":
    HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
