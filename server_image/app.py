from urllib.parse import quote

from fastapi import FastAPI, File, HTTPException, UploadFile
from fastapi.responses import StreamingResponse
from minio import Minio
from minio.error import S3Error


CHUNK_SIZE = 1024 * 1024


app = FastAPI()

client = Minio(
	'minio:9000',
	access_key='minio',
	secret_key='miniominio',
	secure=False
)


@app.post('/')
def upload_file(name: str, file: UploadFile):
	stream = file.file

	stream.seek(0, 2)
	size = stream.tell()
	stream.seek(0)

	if not client.bucket_exists('app'):
		client.make_bucket('app')

	try:
		client.put_object(
			bucket_name='app',
			object_name=name,
			data=stream,
			length=size,
			content_type='application/octet-stream'
		)
	except S3Error as exc:
		print(exc.code, exc.message)
		raise HTTPException(status_code=500, detail='Can\'t load file')

	return 'ok'


@app.get('/')
def download_file(name: str):
	try:
		stat = client.stat_object('app', name)
		obj = client.get_object('app', name)
	except S3Error as exc:
		 raise HTTPException(status_code=404, detail='File not found')

	def stream_obj():
		try:
			while data := obj.read(CHUNK_SIZE):
				yield data
		finally:
			obj.close()
			obj.release_conn()

	return StreamingResponse(
		stream_obj(),
		media_type='application/octet-stream'
	)
