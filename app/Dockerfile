# syntax=docker/dockerfile:1
FROM python:3.13-slim AS base

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# Pick up Debian security fixes released since the base image was built,
# so the Trivy gate (fail on fixable HIGH/CRITICAL) doesn't block on them.
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY app.py .

# Run as an unprivileged, numeric user so Kubernetes can verify runAsNonRoot.
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app
USER 10001

EXPOSE 8000

# One process, several threads: keeps prometheus_client metrics in a single
# registry (multiple workers would need multiprocess mode).
# Gunicorn's heartbeat dir lives in /tmp, which the pod mounts as an emptyDir
# because the root filesystem is read-only.
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "--workers", "1", "--threads", "4", "--worker-tmp-dir", "/tmp", "--access-logfile", "-", "app:app"]
