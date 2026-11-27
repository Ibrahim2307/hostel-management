FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /srv/hostel

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .
RUN useradd --create-home appuser && chown -R appuser /srv/hostel
USER appuser

EXPOSE 8000
CMD ["sh", "-c", "python manage.py init && exec gunicorn --workers 3 --bind 0.0.0.0:8000 --access-logfile - wsgi:app"]
