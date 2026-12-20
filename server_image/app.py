import os

import boto3
from botocore.exceptions import BotoCoreError, ClientError
from flask import Flask, Response, jsonify, request

app = Flask(__name__)
bucket = os.environ.get("MINIO_BUCKET", "files")
s3 = boto3.client(
    "s3",
    endpoint_url=os.environ.get("MINIO_ENDPOINT", "http://minio:9000"),
    aws_access_key_id=os.environ.get("MINIO_ACCESS_KEY", "minioadmin"),
    aws_secret_access_key=os.environ.get("MINIO_SECRET_KEY", "minioadmin"),
    region_name="us-east-1",
)


def prepare_bucket():
    try:
        s3.head_bucket(Bucket=bucket)
    except ClientError as error:
        if error.response["Error"]["Code"] not in ("404", "NoSuchBucket", "NotFound"):
            raise
        s3.create_bucket(Bucket=bucket)


@app.get("/health")
def health():
    return jsonify(status="ok")


@app.post("/files")
def upload():
    file = request.files.get("file")
    if not file or not file.filename:
        return "Укажите файл\n", 400
    name = os.path.basename(file.filename)
    if name in ("", ".", ".."):
        return "Некорректное имя файла\n", 400
    try:
        prepare_bucket()
        s3.upload_fileobj(file.stream, bucket, name)
    except (BotoCoreError, ClientError) as error:
        app.logger.error("Ошибка MinIO: %s", error)
        return "Не удалось сохранить файл в MinIO\n", 503
    return f"Файл {name} загружен\n", 201


@app.get("/files")
def download():
    name = request.args.get("name", "")
    if not name or name != os.path.basename(name) or name in (".", ".."):
        return "Укажите имя файла\n", 400
    try:
        result = s3.get_object(Bucket=bucket, Key=name)
        data = result["Body"].read()
        result["Body"].close()
    except ClientError as error:
        if error.response["Error"]["Code"] in ("NoSuchKey", "NoSuchBucket", "404"):
            return "Файл не найден\n", 404
        app.logger.error("Ошибка MinIO: %s", error)
        return "Не удалось получить файл из MinIO\n", 503
    except BotoCoreError as error:
        app.logger.error("Ошибка MinIO: %s", error)
        return "Не удалось подключиться к MinIO\n", 503
    return Response(data, mimetype="application/octet-stream")


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000)
