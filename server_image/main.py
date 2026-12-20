from io import BytesIO
from typing import Annotated

from fastapi import Body, FastAPI, HTTPException, Path, Request, Response
from fastapi.responses import JSONResponse
from minio import Minio
from minio.error import S3Error
from pydantic import Field, SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict
from urllib3 import PoolManager, Timeout
from urllib3.exceptions import HTTPError


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="MINIO_", hide_input_in_errors=True)

    endpoint: str = Field(min_length=1, pattern=r"^[^/\s]+$")
    access_key: str = Field(min_length=1)
    secret_key: SecretStr = Field(min_length=1)
    bucket: str = Field(default="files", min_length=3, max_length=63,
                        pattern=r"^[a-z0-9][a-z0-9-]*[a-z0-9]$")
    secure: bool = False


settings = Settings()
client = Minio(
    settings.endpoint,
    access_key=settings.access_key,
    secret_key=settings.secret_key.get_secret_value(),
    secure=settings.secure,
    http_client=PoolManager(timeout=Timeout(connect=2, read=5), retries=False),
)
app = FastAPI(title="Study reports", version="1.0.0")
Filename = Annotated[str, Path(min_length=1, description="Filename without directories")]
errors = {
    422: {"description": "Invalid filename or request body"},
    503: {"description": "Storage unavailable"},
}


def validate_filename(filename: str) -> None:
    if filename in {".", ".."} or any(
        char in "/\\" or ord(char) < 32 or ord(char) == 127 for char in filename
    ):
        raise HTTPException(422, "Filename must not contain directories or control characters")


@app.exception_handler(S3Error)
def storage_error(request: Request, exc: S3Error) -> JSONResponse:
    if request.method == "GET" and exc.code in {"NoSuchKey", "NoSuchBucket", "NoSuchObject"}:
        return JSONResponse(status_code=404, content={"detail": "File not found"})
    return JSONResponse(status_code=503, content={"detail": "Storage unavailable"})


@app.exception_handler(HTTPError)
def connection_error(request: Request, exc: HTTPError) -> JSONResponse:
    return JSONResponse(status_code=503, content={"detail": "Storage unavailable"})


@app.post("/files/{filename}", summary="Upload or overwrite a file", responses=errors)
def upload(
    filename: Filename,
    data: Annotated[bytes, Body(media_type="application/octet-stream",
                                description="Raw file bytes")] = b"",
) -> dict[str, str]:
    validate_filename(filename)
    if not client.bucket_exists(settings.bucket):
        try:
            client.make_bucket(settings.bucket)
        except S3Error as exc:
            if exc.code != "BucketAlreadyOwnedByYou":
                raise
    client.put_object(settings.bucket, filename, BytesIO(data), len(data),
                      content_type="application/octet-stream")
    return {"filename": filename}


@app.get(
    "/files/{filename}",
    summary="Download a file",
    response_class=Response,
    responses={
        **errors,
        200: {"content": {"application/octet-stream": {
            "schema": {"type": "string", "format": "binary"},
        }}},
        404: {"description": "File or bucket not found"},
    },
)
def download(filename: Filename) -> Response:
    validate_filename(filename)
    obj = client.get_object(settings.bucket, filename)
    try:
        data = obj.read()
    finally:
        obj.close()
        obj.release_conn()
    return Response(data, media_type="application/octet-stream")
