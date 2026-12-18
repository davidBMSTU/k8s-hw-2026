import os

import boto3
from botocore.exceptions import ClientError
from fastapi import FastAPI, Body, HTTPException
from fastapi.responses import Response

app = FastAPI()

storage = boto3.client(
    "s3",
    endpoint_url="http://" + os.environ["MINIO_ENDPOINT"],
    aws_access_key_id=os.environ["MINIO_ACCESS_KEY"],
    aws_secret_access_key=os.environ["MINIO_SECRET_KEY"],
    region_name="us-east-1"
)

BUCKET_NAME = "images"


@app.post("/images/{filename}")
def save_image(filename: str, content: bytes = Body(...)):
    try:
        storage.head_bucket(Bucket=BUCKET_NAME)
    except ClientError as error:
        if error.response["Error"]["Code"] in ("404", "NoSuchBucket"):
            storage.create_bucket(Bucket=BUCKET_NAME)
        else:
            raise
    storage.put_object(Bucket=BUCKET_NAME, Key=filename, Body=content)
    return {"filename": filename, "size": len(content)}


@app.get("/images/{filename}")
def get_image(filename: str):
    try:
        result = storage.get_object(Bucket=BUCKET_NAME, Key=filename)
    except ClientError as error:
        if error.response["Error"]["Code"] in ("NoSuchKey", "NoSuchBucket"):
            raise HTTPException(404, "Image not found")
        raise
    with result["Body"] as body:
        content = body.read()
    return Response(
        content=content,
        media_type="application/octet-stream"
    )
