import os
from io import BytesIO

from flask import Flask, abort, request, send_file
from minio import Minio
from minio.error import S3Error
from urllib3.exceptions import HTTPError


app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 16 * 1024 * 1024

storage = Minio(
    os.environ["MINIO_ENDPOINT"],
    access_key=os.environ["MINIO_ACCESS_KEY"],
    secret_key=os.environ["MINIO_SECRET_KEY"],
    secure=False,
)
bucket = os.environ.get("MINIO_BUCKET", "lab-files")


def validate_filename(filename):
    if not filename.strip() or filename in {".", ".."}:
        abort(400, "Invalid filename")
    if len(filename.encode("utf-8")) > 1024 or any(ord(char) < 32 for char in filename):
        abort(400, "Invalid filename")


@app.post("/files/<filename>")
def upload_file(filename):
    validate_filename(filename)
    data = request.get_data(cache=False)
    content_type = request.mimetype or "application/octet-stream"

    try:
        if not storage.bucket_exists(bucket):
            try:
                storage.make_bucket(bucket)
            except S3Error as error:
                if error.code != "BucketAlreadyOwnedByYou":
                    raise

        storage.put_object(
            bucket,
            filename,
            BytesIO(data),
            length=len(data),
            content_type=content_type,
        )
    except (S3Error, HTTPError):
        app.logger.exception("Could not save file to MinIO")
        return {"error": "Could not save the file"}, 502

    return {"filename": filename, "bytes": len(data)}, 201


@app.get("/files/<filename>")
def download_file(filename):
    validate_filename(filename)
    try:
        response = storage.get_object(bucket, filename)
        try:
            data = response.read()
        finally:
            response.close()
            response.release_conn()
    except S3Error as error:
        if error.code in {"NoSuchKey", "NoSuchBucket"}:
            return {"error": "File not found"}, 404
        app.logger.exception("Could not get file from MinIO")
        return {"error": "Could not read the file"}, 502
    except HTTPError:
        app.logger.exception("Could not get file from MinIO")
        return {"error": "Could not read the file"}, 502

    return send_file(
        BytesIO(data),
        download_name=filename,
        as_attachment=True,
        mimetype="application/octet-stream",
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
