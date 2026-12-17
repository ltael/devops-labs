"""Seed a disposable Elasticsearch, synchronize its real roles into OPA, and check decisions."""
import base64
import json
import os
import pathlib
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
ES = "http://127.0.0.1:9200"
OPA = "http://127.0.0.1:8181"
PASSWORD = os.environ["ELASTIC_PASSWORD"]
AUTH = "Basic " + base64.b64encode(("elastic:" + PASSWORD).encode()).decode()


def request(base, path, method="GET", body=None):
    headers = {"Content-Type": "application/json"}
    if base == ES:
        headers["Authorization"] = AUTH
    payload = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(base + path, data=payload, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=15) as response:
            raw = response.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        raise RuntimeError(f"{method} {path}: HTTP {error.code}: {error.read().decode()}") from error


def ready(base, path):
    for attempt in range(120):
        try:
            request(base, path)
            return
        except (RuntimeError, urllib.error.URLError, TimeoutError, ConnectionError):
            if attempt == 119:
                raise
            time.sleep(2)


def main():
    ready(ES, "/_cluster/health?wait_for_status=yellow&timeout=5s")
    ready(OPA, "/health")
    print("Elasticsearch version:", request(ES, "/")["version"]["number"])
    print("OPA server:", request(OPA, "/health"))
    cases = json.loads((ROOT / "examples/cases.json").read_text(encoding="utf-8"))["cases"]

    request(ES, "/_index_template/lab5_logs", "PUT", {
        "index_patterns": ["logs"], "priority": 500, "data_stream": {},
        "template": {"mappings": {"properties": {"@timestamp": {"type": "date"}, "message": {"type": "keyword"}}}}
    })
    streams = request(ES, "/_data_stream")["data_streams"]
    if not any(s["name"] == "logs" for s in streams):
        request(ES, "/_data_stream/logs", "PUT")
    request(ES, "/logs/_doc?op_type=create&refresh=true", "POST",
            {"@timestamp": "2026-01-01T00:00:00Z", "message": "lab5 demo"})

    # These are actual native Elasticsearch security roles, not assigned to any user.
    for case in cases:
        request(ES, "/_security/role/lab5_" + case["name"], "PUT", case["role"])
    names = ",".join("lab5_" + c["name"] for c in cases)
    roles = request(ES, "/_security/role/" + names)
    data_streams = [stream["name"] for stream in request(ES, "/_data_stream")["data_streams"]]
    snapshot = {"roles": roles, "data_streams": data_streams}
    request(OPA, "/v1/data/elasticsearch", "PUT", snapshot)
    actual_data = request(OPA, "/v1/data/elasticsearch")["result"]
    assert actual_data == snapshot, "OPA snapshot differs from Elasticsearch"
    print("Synchronized security roles:", len(roles))
    print("Elasticsearch data streams:", data_streams)
    print("Example writer from Elasticsearch:", json.dumps(roles["lab5_writer_ok"], sort_keys=True))
    print("=== OPA REST API decisions ===")
    passed = 0
    for case in cases:
        inp = {"role_name": "lab5_" + case["name"], "kind": case["kind"]}
        result = request(OPA, "/v1/data/lab5/roles/allow", "POST", {"input": inp})["result"]
        print(f"{case['name']:24} expected={str(case['expected']):5} actual={str(result):5}")
        assert result == case["expected"], f"Wrong decision: {case['name']}"
        passed += 1
    result = request(OPA, "/v1/data/lab5/roles/allow", "POST", {
        "input": {"role_name": "missing", "kind": "writer"}})["result"]
    assert result is False
    print("missing role             expected=False actual=False")
    print(f"PASS: {passed + 1}/{len(cases) + 1} integration checks")


if __name__ == "__main__":
    main()
