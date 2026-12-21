import io
import os
from flask import Flask, jsonify, request, send_file
from minio import Minio
from minio.error import S3Error

app = Flask(__name__)

MINIO_ENDPOINT = os.getenv("MINIO_ENDPOINT", "minio:9000")
MINIO_ACCESS_KEY = os.getenv("MINIO_ACCESS_KEY", "minioadmin")
MINIO_SECRET_KEY = os.getenv("MINIO_SECRET_KEY", "minioadmin123")
MINIO_BUCKET = os.getenv("MINIO_BUCKET", "files")

client = Minio(
    MINIO_ENDPOINT,
    access_key=MINIO_ACCESS_KEY,
    secret_key=MINIO_SECRET_KEY,
    secure=False,
)


def ensure_bucket():
    if not client.bucket_exists(MINIO_BUCKET):
        client.make_bucket(MINIO_BUCKET)


@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "ok"}), 200


@app.route("/files", methods=["POST"])
def upload_file():
    if "file" not in request.files:
        return jsonify({"error": "file field is required"}), 400

    uploaded = request.files["file"]
    filename = os.path.basename(uploaded.filename or "")
    if not filename:
        return jsonify({"error": "empty filename"}), 400

    data = uploaded.read()
    ensure_bucket()

    client.put_object(
        MINIO_BUCKET,
        filename,
        io.BytesIO(data),
        length=len(data),
        content_type=uploaded.content_type or "application/octet-stream",
    )

    return jsonify({
        "message": "uploaded",
        "bucket": MINIO_BUCKET,
        "filename": filename,
        "size": len(data),
    }), 201


@app.route("/files/<path:filename>", methods=["GET"])
def download_file(filename):
    object_name = os.path.basename(filename)
    ensure_bucket()

    resp = None
    try:
        resp = client.get_object(MINIO_BUCKET, object_name)
        data = resp.read()
    except S3Error as err:
        if err.code == "NoSuchKey":
            return jsonify({"error": "file not found"}), 404
        return jsonify({"error": str(err)}), 500
    finally:
        if resp is not None:
            resp.close()
            resp.release_conn()

    return send_file(
        io.BytesIO(data),
        download_name=object_name,
        as_attachment=True,
    )