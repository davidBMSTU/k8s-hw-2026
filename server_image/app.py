"""Small HTTP gateway between clients and a MinIO S3 bucket."""

import io
import logging
import os
import threading
from typing import Optional

import boto3
from botocore.client import Config
from botocore.exceptions import BotoCoreError, ClientError
from flask import Flask, jsonify, request, send_file
from werkzeug.exceptions import RequestEntityTooLarge

logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = int(os.getenv("MAX_UPLOAD_MB", "100")) * 1024 * 1024

MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "http://minio:9000")
MINIO_ACCESS_KEY = os.getenv("MINIO_ROOT_USER", "minioadmin")
MINIO_SECRET_KEY = os.getenv("MINIO_ROOT_PASSWORD", "minioadmin123")
MINIO_BUCKET = os.getenv("MINIO_BUCKET", "uploads")

s3 = boto3.client(
    "s3",
    endpoint_url=MINIO_ENDPOINT,
    aws_access_key_id=MINIO_ACCESS_KEY,
    aws_secret_access_key=MINIO_SECRET_KEY,
    region_name="us-east-1",
    config=Config(
        signature_version="s3v4",
        s3={"addressing_style": "path"},
        connect_timeout=3,
        read_timeout=15,
        retries={"max_attempts": 2, "mode": "standard"},
    ),
)

_bucket_lock = threading.Lock()
_bucket_ready = False


def ensure_bucket() -> None:
    """Create the configured bucket once; safe for concurrent worker processes."""
    global _bucket_ready
    if _bucket_ready:
        return

    with _bucket_lock:
        if _bucket_ready:
            return
        try:
            s3.head_bucket(Bucket=MINIO_BUCKET)
        except ClientError as exc:
            code = str(exc.response.get("Error", {}).get("Code", ""))
            status = exc.response.get("ResponseMetadata", {}).get("HTTPStatusCode")
            if code not in {"404", "NoSuchBucket", "NotFound"} and status != 404:
                raise
            try:
                s3.create_bucket(Bucket=MINIO_BUCKET)
            except ClientError as create_exc:
                # Another worker may have created the bucket at the same time.
                create_code = str(create_exc.response.get("Error", {}).get("Code", ""))
                if create_code not in {"BucketAlreadyOwnedByYou", "BucketAlreadyExists"}:
                    raise
        _bucket_ready = True
        app.logger.info("MinIO bucket '%s' is ready", MINIO_BUCKET)


def object_name(filename: Optional[str]) -> str:
    """Keep object keys flat and prevent path traversal through a filename."""
    if not filename:
        raise ValueError("Имя файла не задано")
    normalized = filename.replace("\\", "/").rsplit("/", 1)[-1].strip()
    if not normalized or normalized in {".", ".."} or "\x00" in normalized:
        raise ValueError("Некорректное имя файла")
    return normalized


@app.get("/")
def index():
    return jsonify(
        service="cloud-file-storage",
        upload="POST /api/files (multipart field: file)",
        download="GET /api/files/<filename>",
    )


@app.get("/health/live")
def liveness():
    return jsonify(status="alive"), 200


@app.get("/health/ready")
def readiness():
    try:
        ensure_bucket()
        # Do not rely only on the process-local bucket cache: MinIO can become
        # unavailable or restart after the first successful readiness check.
        s3.head_bucket(Bucket=MINIO_BUCKET)
        return jsonify(status="ready", bucket=MINIO_BUCKET), 200
    except (BotoCoreError, ClientError) as exc:
        app.logger.warning("MinIO is not ready yet: %s", exc)
        return jsonify(status="not_ready", reason="MinIO is unavailable"), 503


@app.post("/api/files")
def upload_file():
    uploaded = request.files.get("file")
    if uploaded is None or not uploaded.filename:
        return jsonify(error="Передайте файл в multipart-поле 'file'"), 400

    try:
        key = object_name(uploaded.filename)
        ensure_bucket()
        s3.upload_fileobj(
            uploaded.stream,
            MINIO_BUCKET,
            key,
            ExtraArgs={"ContentType": uploaded.mimetype or "application/octet-stream"},
        )
        app.logger.info("Uploaded object '%s' to bucket '%s'", key, MINIO_BUCKET)
        return jsonify(status="uploaded", filename=key, bucket=MINIO_BUCKET), 201
    except ValueError as exc:
        return jsonify(error=str(exc)), 400
    except (BotoCoreError, ClientError):
        app.logger.exception("Failed to upload object")
        return jsonify(error="Не удалось сохранить файл в MinIO"), 502


@app.get("/api/files/<path:filename>")
def download_file(filename: str):
    try:
        key = object_name(filename)
        ensure_bucket()
        stored = s3.get_object(Bucket=MINIO_BUCKET, Key=key)
        content = stored["Body"].read()
        return send_file(
            io.BytesIO(content),
            mimetype=stored.get("ContentType", "application/octet-stream"),
            as_attachment=True,
            download_name=key,
            max_age=0,
        )
    except ValueError as exc:
        return jsonify(error=str(exc)), 400
    except ClientError as exc:
        code = str(exc.response.get("Error", {}).get("Code", ""))
        if code in {"NoSuchKey", "NoSuchObject", "404", "NotFound"}:
            return jsonify(error="Файл не найден", filename=filename), 404
        app.logger.exception("MinIO returned an error while downloading '%s'", filename)
        return jsonify(error="Не удалось получить файл из MinIO"), 502
    except BotoCoreError:
        app.logger.exception("MinIO connection failed while downloading '%s'", filename)
        return jsonify(error="MinIO недоступен"), 502


@app.errorhandler(RequestEntityTooLarge)
def file_too_large(_error):
    return jsonify(error=f"Размер файла превышает лимит {app.config['MAX_CONTENT_LENGTH'] // (1024 * 1024)} MiB"), 413


if __name__ == "__main__":
    # Local development only; the container starts the app through Gunicorn.
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "8080")))
