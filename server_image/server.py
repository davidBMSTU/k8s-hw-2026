"""Small HTTP document store backed by an S3-compatible MinIO bucket."""
import json
import logging
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

import boto3
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError

BUCKET = os.getenv('S3_BUCKET', 'documents')
MAX_SIZE = 64 * 1024 * 1024
LOG = logging.getLogger(__name__)


def make_s3():
    return boto3.client(
        's3', endpoint_url=os.environ['S3_ENDPOINT'],
        aws_access_key_id=os.environ['S3_ACCESS_KEY'],
        aws_secret_access_key=os.environ['S3_SECRET_KEY'],
        region_name='us-east-1',
        config=Config(signature_version='s3v4', s3={'addressing_style': 'path'},
                      connect_timeout=3, read_timeout=15,
                      retries={'total_max_attempts': 2},
                      request_checksum_calculation='when_required',
                      response_checksum_validation='when_required'),
    )


def ensure_bucket(s3):
    try:
        s3.head_bucket(Bucket=BUCKET)
    except ClientError as exc:
        if exc.response['Error']['Code'] not in ('404', 'NoSuchBucket', 'NotFound'):
            raise
        try:
            s3.create_bucket(Bucket=BUCKET)
        except ClientError as create_error:
            if create_error.response['Error']['Code'] != 'BucketAlreadyOwnedByYou':
                raise


def object_name(path):
    params = parse_qs(urlsplit(path).query, keep_blank_values=True, errors='strict')
    names = params.get('name', [])
    if len(names) != 1:
        raise ValueError('Specify one file name in the name parameter')
    name = names[0]
    if (not name or name in ('.', '..') or '/' in name or '\\' in name
            or any(ord(char) < 32 or ord(char) == 127 for char in name)
            or len(name.encode('utf-8')) > 255):
        raise ValueError('Invalid file name')
    return name


class Handler(BaseHTTPRequestHandler):
    def respond(self, status, data, content_type='application/octet-stream'):
        self.send_response(status)
        self.send_header('Content-Type', content_type)
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def reply(self, http_status, **payload):
        self.respond(http_status, json.dumps(payload, ensure_ascii=False).encode(),
                     'application/json; charset=utf-8')

    def storage_error(self, exc):
        LOG.warning('Storage request failed: %s', exc)
        self.reply(503, error='Storage unavailable')

    def do_GET(self):
        route = urlsplit(self.path).path
        if route == '/healthz':
            self.reply(200, status='ok')
            return
        if route == '/readyz':
            try:
                ensure_bucket(self.server.s3)
                self.reply(200, status='ready')
            except (ClientError, BotoCoreError) as exc:
                self.storage_error(exc)
            return
        if route != '/files':
            self.reply(404, error='Unknown route')
            return
        try:
            name = object_name(self.path)
        except ValueError as exc:
            self.reply(400, error=str(exc))
            return
        try:
            result = self.server.s3.get_object(Bucket=BUCKET, Key=name)
            body = result['Body']
            try:
                data = body.read()
            finally:
                body.close()
        except ClientError as exc:
            if exc.response['Error']['Code'] in ('NoSuchKey', '404', 'NotFound'):
                self.reply(404, error='File not found')
            else:
                self.storage_error(exc)
            return
        except BotoCoreError as exc:
            self.storage_error(exc)
            return
        self.respond(200, data)

    def do_POST(self):
        if urlsplit(self.path).path != '/files':
            self.reply(404, error='Unknown route')
            return
        try:
            name = object_name(self.path)
            size = int(self.headers.get('Content-Length', '-1'))
            if size < 0:
                raise ValueError('Valid Content-Length required')
        except ValueError as exc:
            self.reply(400, error=str(exc))
            return
        if size > MAX_SIZE:
            self.reply(413, error='File exceeds 64 MiB limit')
            return
        data = self.rfile.read(size)
        if len(data) != size:
            self.reply(400, error='Incomplete upload')
            return
        try:
            ensure_bucket(self.server.s3)
            self.server.s3.put_object(Bucket=BUCKET, Key=name, Body=data,
                                      ContentType='application/octet-stream')
        except (ClientError, BotoCoreError) as exc:
            self.storage_error(exc)
            return
        self.reply(201, status='uploaded', name=name, bytes=size)


def main():
    logging.basicConfig(level=logging.INFO)
    with ThreadingHTTPServer(('0.0.0.0', 8080), Handler) as server:
        server.s3 = make_s3()
        server.serve_forever()


if __name__ == '__main__':
    main()
