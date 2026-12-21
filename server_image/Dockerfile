FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app.py .

EXPOSE 7272

CMD ["gunicorn", "-b", "0.0.0.0:7272", "--workers", "2", "app:app"]