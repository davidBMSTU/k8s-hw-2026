from flask import Flask, abort, request, send_file
from minio import Minio
from minio.error import S3Error

app = Flask(__name__)
storage = Minio("minio:9000", "minioadmin", "minioadmin", secure=False)
bucket = "notes"

if not storage.bucket_exists(bucket):
    storage.make_bucket(bucket)


@app.post("/")
def write():
    storage.put_object(bucket, request.args["name"], request.stream, request.content_length)
    return "OK\n"


@app.get("/")
def read():
    name = request.args["name"]
    try:
        obj = storage.get_object(bucket, name)
    except S3Error as error:
        if error.code == "NoSuchKey":
            abort(404)
        raise
    return send_file(obj, download_name=name, as_attachment=True)


app.run(host="0.0.0.0", port=7272)
