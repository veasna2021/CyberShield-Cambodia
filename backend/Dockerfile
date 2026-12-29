FROM python:3.13-slim-bookworm AS base
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
WORKDIR /srv
RUN apt-get update && apt-get install -y --no-install-recommends tesseract-ocr tesseract-ocr-khm tesseract-ocr-eng \
    && rm -rf /var/lib/apt/lists/*
COPY backend/requirements.txt backend/requirements-dev.txt ./
RUN pip install -r requirements.txt
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app
COPY shared /srv/shared
COPY backend/app ./app
COPY backend/migrations ./migrations
COPY backend/alembic.ini ./
ENV SHARED_DIR=/srv/shared

FROM base AS test
RUN pip install -r requirements-dev.txt
COPY backend/pyproject.toml ./

FROM base AS runtime
USER app
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--proxy-headers", "--forwarded-allow-ips", "*", "--no-server-header", "--no-access-log"]
