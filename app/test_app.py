import app as app_module
from app import app


def client():
    return app.test_client()


def test_index_returns_greeting_and_version():
    r = client().get("/")
    assert r.status_code == 200
    body = r.get_json()
    assert body["message"] == app_module.GREETING
    assert "version" in body


def test_probes():
    assert client().get("/healthz").status_code == 200
    assert client().get("/readyz").status_code == 200


def test_metrics_count_requests_but_not_probes():
    c = client()
    c.get("/")
    c.get("/healthz")
    text = c.get("/metrics").get_data(as_text=True)
    assert 'http_requests_total{method="GET",path="/",status="200"}' in text
    assert 'path="/healthz"' not in text
    assert "http_request_duration_seconds_bucket" in text


def test_unknown_path_is_404_and_counted_as_unmatched():
    c = client()
    assert c.get("/nope").status_code == 404
    text = c.get("/metrics").get_data(as_text=True)
    assert 'path="unmatched",status="404"' in text


def test_fault_rate_is_off_by_default():
    assert app_module.FAULT_RATE == 0


def test_fault_rate_returns_counted_500s_but_keeps_probes_healthy(monkeypatch):
    monkeypatch.setattr(app_module, "FAULT_RATE", 1.0)
    c = client()
    assert c.get("/").status_code == 500
    assert c.get("/healthz").status_code == 200
    assert c.get("/readyz").status_code == 200
    text = c.get("/metrics").get_data(as_text=True)
    assert 'http_requests_total{method="GET",path="/",status="500"}' in text
