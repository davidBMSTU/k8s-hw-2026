FROM python:3.12-alpine

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1

WORKDIR /app

RUN apk --no-cache upgrade

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app.py ./app.py

CMD ["fastapi", "run", "app.py", "--host", "0.0.0.0", "--port", "7272"]
