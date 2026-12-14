"""Мини-хранилище конспектов: POST /files/<name> — загрузить, GET /files/<name> — скачать."""
import io
import os

from flask import Flask, Response, abort, request
from minio import Minio
from minio.error import S3Error
from werkzeug.utils import secure_filename

app = Flask(__name__)

BUCKET = os.environ.get("MINIO_BUCKET", "notes")
client = Minio(
    os.environ.get("MINIO_ENDPOINT", "minio:9000"),
    access_key=os.environ["MINIO_ACCESS_KEY"],
    secret_key=os.environ["MINIO_SECRET_KEY"],
    secure=False,
)


def ensure_bucket():
    if not client.bucket_exists(BUCKET):
        client.make_bucket(BUCKET)


@app.get("/healthz")
def healthz():
    return "ok\n"


@app.post("/files/<name>")
def upload(name):
    name = secure_filename(name)
    if not name:
        abort(400, "bad file name")
    data = request.get_data()
    try:
        ensure_bucket()
        client.put_object(BUCKET, name, io.BytesIO(data), len(data))
    except Exception as e:
        return Response(f"storage error: {e}\n", status=503)
    return Response(f"uploaded {name} ({len(data)} bytes)\n", status=201)


@app.get("/files/<name>")
def download(name):
    name = secure_filename(name)
    try:
        obj = client.get_object(BUCKET, name)
        try:
            body = obj.read()
        finally:
            obj.close()
            obj.release_conn()
    except S3Error as e:
        if e.code in ("NoSuchKey", "NoSuchBucket"):
            abort(404, "file not found")
        return Response(f"storage error: {e}\n", status=503)
    except Exception as e:
        return Response(f"storage error: {e}\n", status=503)
    return Response(
        body,
        mimetype="application/octet-stream",
        headers={"Content-Disposition": f'attachment; filename="{name}"'},
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080, threaded=True)
