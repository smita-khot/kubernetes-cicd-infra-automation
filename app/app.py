"""
Minimal demo service for the Kubernetes CI/CD & Infrastructure
Automation project.

Exposes:
  GET /          -> basic landing response
  GET /health     -> liveness/readiness probe target (k8s/deployment.yaml)
  GET /metrics     -> Prometheus-format metrics, scraped by the
                       kube-prometheus-stack ServiceMonitor
"""

import os
import socket
import time

from flask import Flask, Response, jsonify

app = Flask(__name__)

APP_VERSION = os.environ.get("APP_VERSION", "0.0.0-dev")
START_TIME = time.time()

# Simple in-process counters — enough to prove metrics flow end-to-end
# through Prometheus/Grafana without pulling in a metrics library.
REQUEST_COUNTS = {"/": 0, "/health": 0}


@app.route("/")
def index():
    REQUEST_COUNTS["/"] += 1
    return jsonify(
        message="kubernetes-cicd-infra-automation demo service",
        version=APP_VERSION,
        hostname=socket.gethostname(),
    )


@app.route("/health")
def health():
    REQUEST_COUNTS["/health"] += 1
    return jsonify(status="healthy", version=APP_VERSION), 200


@app.route("/metrics")
def metrics():
    uptime_seconds = time.time() - START_TIME
    lines = [
        "# HELP demo_app_uptime_seconds Time since the process started",
        "# TYPE demo_app_uptime_seconds gauge",
        f"demo_app_uptime_seconds {uptime_seconds:.2f}",
        "# HELP demo_app_requests_total Total requests received per path",
        "# TYPE demo_app_requests_total counter",
    ]
    for path, count in REQUEST_COUNTS.items():
        lines.append(f'demo_app_requests_total{{path="{path}"}} {count}')

    return Response("\n".join(lines) + "\n", mimetype="text/plain")


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 8080))
    app.run(host="0.0.0.0", port=port)
