FROM python:3.8

RUN apt-get update && \
    apt-get install -y --no-install-recommends default-libmysqlclient-dev pkg-config build-essential && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements.txt .
RUN pip install --upgrade pip && \
    pip install -r requirements.txt

COPY . .

EXPOSE 8080

CMD python manage.py migrate && python manage.py runserver 0.0.0.0:8080
