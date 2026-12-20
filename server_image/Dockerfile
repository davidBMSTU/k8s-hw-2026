FROM python:3.12-slim
WORKDIR /app
RUN pip install --no-cache-dir Flask==3.1.3 minio==7.2.18
COPY server.py .
CMD ["python", "server.py"]
