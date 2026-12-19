import io
import os
from flask import Flask, jsonify, request, send_file
from minio import Minio
from minio.error import S3Error

app = Flask(__name__)

MINIO_ENDPOINT = os.environ.get("MINIO_ENDPOINT", "minio:9000")
MINIO_ACCESS_KEY = os.environ.get("MINIO_ACCESS_KEY", "minioadmin")
MINIO_SECRET_KEY = os.environ.get("MINIO_SECRET_KEY", "minioadmin123")
MINIO_BUCKET = os.environ.get("MINIO_BUCKET", "reports")
MINIO_SECURE = os.environ.get("MINIO_SECURE", "false").lower() == "true"

client = Minio(
    MINIO_ENDPOINT,
    access_key=MINIO_ACCESS_KEY,
    secret_key=MINIO_SECRET_KEY,
    secure=MINIO_SECURE,
)


def ensure_bucket():
    if not client.bucket_exists(MINIO_BUCKET):
        client.make_bucket(MINIO_BUCKET)


def clean_filename(raw_name):
    if not raw_name:
        return ""
    name = os.path.basename(raw_name).strip()
    if name in ("", ".", ".."):
        return ""
    return name


@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "ok"}), 200


@app.route("/reports", methods=["POST"])
def upload_report():
    if "file" not in request.files:
        return jsonify({"error": "missing file field"}), 400

    uploaded = request.files["file"]
    filename = clean_filename(uploaded.filename)
    if not filename:
        return jsonify({"error": "invalid filename"}), 400

    data = uploaded.read()
    content_type = uploaded.mimetype or "application/octet-stream"

    try:
        ensure_bucket()
        client.put_object(
            MINIO_BUCKET,
            filename,
            io.BytesIO(data),
            length=len(data),
            content_type=content_type,
        )
    except S3Error as err:
        return jsonify({"error": err.message or str(err)}), 500
    except Exception as err:
        return jsonify({"error": str(err)}), 503

    return jsonify(
        {
            "status": "uploaded",
            "bucket": MINIO_BUCKET,
            "filename": filename,
            "size": len(data),
        }
    ), 201


@app.route("/reports", methods=["GET"])
def download_report():
    filename = clean_filename(request.args.get("name"))
    if not filename:
        return jsonify({"error": "missing name parameter"}), 400

    response = None
    try:
        response = client.get_object(MINIO_BUCKET, filename)
        data = response.read()
        content_type = response.headers.get("Content-Type", "application/octet-stream")
    except S3Error as err:
        if err.code in ("NoSuchKey", "NoSuchBucket"):
            return jsonify({"error": "file not found"}), 404
        return jsonify({"error": err.message or str(err)}), 500
    except Exception as err:
        return jsonify({"error": str(err)}), 503
    finally:
        if response is not None:
            response.close()
            response.release_conn()

    return send_file(
        io.BytesIO(data),
        mimetype=content_type,
        as_attachment=True,
        download_name=filename,
    )
