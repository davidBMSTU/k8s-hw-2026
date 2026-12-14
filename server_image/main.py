import os

from fastapi import FastAPI, HTTPException, Response, UploadFile
from minio import Minio
from minio.error import S3Error

BUCKET = "labs"

app = FastAPI(title="Lab archive")
storage = Minio(
    os.environ["MINIO_HOST"],
    access_key=os.environ["MINIO_USER"],
    secret_key=os.environ["MINIO_PASSWORD"],
    secure=False,
)


@app.post("/labs", status_code=201)
def save_lab(file: UploadFile):
    if not storage.bucket_exists(BUCKET):
        storage.make_bucket(BUCKET)
    storage.put_object(BUCKET, file.filename, file.file, file.size)
    return {"name": file.filename, "size": file.size}


@app.get("/labs")
def get_lab(name: str):
    try:
        lab = storage.get_object(BUCKET, name)
    except S3Error as e:
        raise HTTPException(404, f"minio: {e.message}")
    return Response(lab.read(), media_type="application/octet-stream")
