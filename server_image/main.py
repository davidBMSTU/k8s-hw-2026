import os

from fastapi import FastAPI, UploadFile, HTTPException
from fastapi.responses import StreamingResponse
from minio import Minio
from minio.error import S3Error

api = FastAPI()

minio = Minio(
    os.environ["MINIO_ENDPOINT"],
    access_key=os.environ["MINIO_ACCESS_KEY"],
    secret_key=os.environ["MINIO_SECRET_KEY"],
    secure=False
)

BUCKET = "documents"


@api.post("/upload")
def upload(file: UploadFile):
    if not minio.bucket_exists(BUCKET):
        minio.make_bucket(BUCKET)

    minio.put_object(
        BUCKET,
        file.filename,
        file.file,
        length=-1,
        part_size=10 * 1024 * 1024
    )

    return {"uploaded": file.filename}


@api.get("/download/{filename}")
def download(filename: str):
    try:
        object = minio.get_object(BUCKET, filename)
    except S3Error as error:
        if error.code in ("NoSuchKey", "NoSuchBucket"):
            raise HTTPException(404, "File not found")
        raise

    def stream():
        try:
            yield from object.stream(64 * 1024)
        finally:
            object.close()
            object.release_conn()

    return StreamingResponse(
        stream(),
        media_type="application/octet-stream"
    )
