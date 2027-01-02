FROM python:3.11-bookworm

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .

ENTRYPOINT ["python", "manage.py", "runserver", "0.0.0.0:8080", "--noreload"]
