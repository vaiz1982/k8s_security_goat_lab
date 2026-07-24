"""
metadata-service: intentionally vulnerable to SSRF for the Kubernetes Goat lab.
Simulates a common real-world pattern: a backend that fetches a
user-supplied URL server-side, with no allow-list, exposing internal-only
endpoints (like the mocked cloud metadata service below).

Intentional vulnerabilities:
  1. Unrestricted SSRF via /fetch?url=
  2. Mocked internal metadata endpoint reachable only from inside the pod,
     exfiltrated through the SSRF
"""
import os
import urllib.request
from flask import Flask, request, jsonify

app = Flask(__name__)
REQUEST_COUNT = {"fetch": 0, "metadata_hits": 0}

# Simulated cloud-provider metadata endpoint (normally 169.254.169.254)
INTERNAL_SECRET = "aws-role-creds:AKIA_FAKE_EXAMPLE_KEY_DO_NOT_USE"

@app.route("/")
def index():
    return jsonify(service="metadata-service", status="running")

@app.route("/internal/latest/meta-data/iam/security-credentials")
def fake_metadata():
    REQUEST_COUNT["metadata_hits"] += 1
    return jsonify(credentials=INTERNAL_SECRET, flag="GOAT{ssrf_t0_m3t4d4t4_s3rv1c3}")

# --- Vulnerability 1: unrestricted SSRF ---
@app.route("/fetch")
def fetch():
    REQUEST_COUNT["fetch"] += 1
    url = request.args.get("url", "")
    if not url:
        return jsonify(error="missing url param"), 400
    try:
        with urllib.request.urlopen(url, timeout=3) as resp:
            body = resp.read().decode(errors="replace")
        return jsonify(url=url, body=body)
    except Exception as e:
        return jsonify(error=str(e)), 500

@app.route("/metrics")
def metrics():
    lines = [
        "# HELP goat_metadata_requests_total Requests to metadata-service",
        "# TYPE goat_metadata_requests_total counter",
        'goat_metadata_requests_total{route="fetch"} ' + str(REQUEST_COUNT["fetch"]),
        'goat_metadata_requests_total{route="metadata_hit"} ' + str(REQUEST_COUNT["metadata_hits"]),
    ]
    return "\n".join(lines) + "\n", 200, {"Content-Type": "text/plain"}

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5001, debug=False)
