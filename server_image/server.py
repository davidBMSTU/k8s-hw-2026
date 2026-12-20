import os
from fastapi import FastAPI, UploadFile, File, HTTPException
from fastapi.responses import StreamingResponse
from minio import Minio
from minio.error import S3Error

app = FastAPI(title="MiniCloud")

BUCKET = os.getenv("MINIO_BUCKET", "files")
client = Minio(
    os.getenv("MINIO_ENDPOINT", "localhost:9000"),
    access_key=os.environ["MINIO_ROOT_USER"],
    secret_key=os.environ["MINIO_ROOT_PASSWORD"],
    secure=False
)

@app.post("/files", status_code=201)
def upload(file: UploadFile=File(...)):
    if not client.bucket_exists(BUCKET):
        client.make_bucket(BUCKET)
    client.put_object(BUCKET, file.filename, file.file,
                      length=-1, part_size=5*1024*1024,
                      content_type = file.content_type
                      )
    return {"status": "uploaded", "name": file.filename}

@app.get("/files/{filename}")
def download(filename):
    try:
        obj = client.get_object(BUCKET, filename)
    except S3Error:
        raise HTTPException(statuse_code=404, detail="No such file")

    def stream():
        try:
            yield from obj.stream(1024*1024)
        finally:
            obj.close()
            obj.release_conn()
    return StreamingResponse(
        stream(),
        media_type="application/octet-stream",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )