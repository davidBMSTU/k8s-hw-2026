import os

import boto3
from botocore.config import Config
from botocore.exceptions import ClientError
from flask import Flask, abort, request, send_file

app = Flask(__name__)

MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000")
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY", "minioadmin")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY", "minioadmin")
MINIO_BUCKET = os.getenv("MINIO_BUCKET", "uploads")

client = boto3.client(
    "s3",
    endpoint_url=MINIO_ENDPOINT,
    aws_access_key_id=MINIO_ACCESS_KEY,
    aws_secret_access_key=MINIO_SECRET_KEY,
    config=Config(signature_version="s3v4"),
)


def ensure_bucket():
    try:
        client.head_bucket(Bucket=MINIO_BUCKET)
    except ClientError as error:
        status = error.response.get("ResponseMetadata", {}).get("HTTPStatusCode")
        if status != 404:
            raise
        client.create_bucket(Bucket=MINIO_BUCKET)


@app.post("/files/<path:name>")
def upload(name):
    ensure_bucket()
    client.upload_fileobj(
        Fileobj=request.stream,
        Bucket=MINIO_BUCKET,
        Key=name,
        ExtraArgs={"ContentType": request.mimetype or "application/octet-stream"},
    )
    return {"stored": name}, 201


@app.get("/files/<path:name>")
def download(name):
    try:
        response = client.get_object(Bucket=MINIO_BUCKET, Key=name)
    except ClientError as error:
        code = error.response.get("Error", {}).get("Code")
        if code in ("NoSuchKey", "NoSuchBucket"):
            abort(404, description=f"File not found: {name}")
        raise

    return send_file(
        response["Body"],
        mimetype=response.get("ContentType", "application/octet-stream"),
        as_attachment=True,
        download_name=os.path.basename(name),
    )


@app.get("/health")
def health():
    return {"status": "ok"}


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
