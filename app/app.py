import os
import random
import time

from flask import Flask, Response, abort, g, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

app = Flask(__name__)

VERSION = os.environ.get("APP_VERSION", "dev")
# Injected from AWS Secrets Manager by External Secrets Operator.
GREETING = os.environ.get("GREETING", "hello from python")
# Alert drill: share of requests to / that fail with a 500 (0 = off, 0.5 = half).
# Only settable on the Deployment, so callers can't switch it on.
FAULT_RATE = float(os.environ.get("FAULT_RATE", "0"))

REQUESTS = Counter(
    "http_requests_total",
    "HTTP requests handled",
    ["method", "path", "status"],
)
LATENCY = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency",
    ["method", "path"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5),
)

# Don't record metrics for the probes and the scrape itself.
UNTRACKED = {"/healthz", "/readyz", "/metrics"}


@app.before_request
def _start_timer():
    g.start = time.perf_counter()


@app.after_request
def _record(response):
    path = request.url_rule.rule if request.url_rule else "unmatched"
    if path not in UNTRACKED:
        LATENCY.labels(request.method, path).observe(time.perf_counter() - g.start)
        REQUESTS.labels(request.method, path, str(response.status_code)).inc()
    return response


@app.get("/")
def index():
    if random.random() < FAULT_RATE:
        abort(500)
    return jsonify(message=GREETING, version=VERSION)


@app.get("/healthz")
def healthz():
    return jsonify(status="ok")


@app.get("/readyz")
def readyz():
    return jsonify(status="ready")


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)
