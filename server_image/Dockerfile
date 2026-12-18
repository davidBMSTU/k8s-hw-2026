FROM python:3.11-slim
WORKDIR /server
COPY requirements.txt /server/
RUN python -m pip install --no-cache-dir -r requirements.txt
COPY app.py /server/
EXPOSE 8080
CMD ["python", "-m", "uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8080"]
