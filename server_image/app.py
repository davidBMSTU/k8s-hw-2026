import io
import os
from flask import Flask, request, send_file, jsonify
from minio import Minio
from minio.error import S3Error

app = Flask(__name__)

MINIO_HOST = os.getenv("MINIO_HOST", "minio-svc:9000")
MINIO_USER = os.getenv("MINIO_USER", "adminuser")
MINIO_PASS = os.getenv("MINIO_PASS", "adminpass123")
VAULT_BUCKET = os.getenv("VAULT_BUCKET", "study-notes-vault")

storage_client = Minio(
    MINIO_HOST,
    access_key=MINIO_USER,
    secret_key=MINIO_PASS,
    secure=False
)

def init_vault():
    if not storage_client.bucket_exists(VAULT_BUCKET):
        storage_client.make_bucket(VAULT_BUCKET)

@app.route("/health", methods=["GET"])
def health_check():
    return jsonify({"status": "ok", "vault": VAULT_BUCKET}), 200

@app.route("/notes/upload", methods=["POST"])
def upload_note():
    if "note" not in request.files:
        return jsonify({"error": "Form field 'note' is required"}), 400
    uploaded = request.files["note"]
    if not uploaded.filename:
        return jsonify({"error": "Empty filename"}), 400

    init_vault()
    raw_bytes = uploaded.read()
    storage_client.put_object(
        VAULT_BUCKET,
        uploaded.filename,
        io.BytesIO(raw_bytes),
        length=len(raw_bytes)
    )
    return jsonify({
        "status": "saved",
        "note_name": uploaded.filename,
        "size_bytes": len(raw_bytes)
    }), 201

@app.route("/notes/get/<note_name>", methods=["GET"])
def get_note(note_name):
    try:
        obj = storage_client.get_object(VAULT_BUCKET, note_name)
        content = obj.read()
        obj.close()
        obj.release_conn()
        return send_file(
            io.BytesIO(content),
            download_name=note_name,
            as_attachment=True
        )
    except S3Error:
        return jsonify({"error": f"Note '{note_name}' not found in vault"}), 404

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
