import os

from fastapi import FastAPI, HTTPException, UploadFile
from fastapi.responses import StreamingResponse
from minio import Minio
from minio.error import S3Error

app = FastAPI()
bucket = "notes"
storage = Minio(
    os.getenv("MINIO_ENDPOINT", "minio:9000"),
    access_key=os.environ["MINIO_ROOT_USER"],
    secret_key=os.environ["MINIO_ROOT_PASSWORD"],
    secure=False,
)


@app.post("/files", status_code=201)
def upload(file: UploadFile):
    if not storage.bucket_exists(bucket):
        storage.make_bucket(bucket)
    storage.put_object(bucket, file.filename, file.file, file.size)
    return {"name": file.filename, "size": file.size}


@app.get("/files")
def download(name: str):
    try:
        obj = storage.get_object(bucket, name)
    except S3Error as error:
        if error.code in ("NoSuchKey", "NoSuchBucket"):
            raise HTTPException(404, "File not found") from error
        raise

    def chunks():
        try:
            yield from obj.stream(64 * 1024)
        finally:
            obj.close()
            obj.release_conn()

    return StreamingResponse(chunks(), media_type="application/octet-stream")
