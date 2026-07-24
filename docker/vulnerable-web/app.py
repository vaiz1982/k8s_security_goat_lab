"""
vulnerable-web: intentionally broken Flask app for the Kubernetes Goat lab.
DO NOT deploy outside an isolated training cluster.

Intentional vulnerabilities:
  1. SQL injection in /login (string-formatted query)
  2. Hardcoded secret key + DB creds in source
  3. /debug exposes all environment variables, no auth
  4. Flask debug mode enabled (remote code exec via Werkzeug console)
"""
import os
import sqlite3
from flask import Flask, request, jsonify

app = Flask(__name__)

# --- Vulnerability 2: hardcoded secrets ---
app.config["SECRET_KEY"] = "sup3r-s3cr3t-flask-key-2024"
DB_PASSWORD = "P@ssw0rd123!"  # never do this

REQUEST_COUNT = {"login": 0, "debug": 0, "total": 0}

def init_db():
    conn = sqlite3.connect("/tmp/goat.db")
    conn.execute("CREATE TABLE IF NOT EXISTS users (username TEXT, password TEXT)")
    conn.execute("DELETE FROM users")
    conn.execute("INSERT INTO users VALUES ('admin', 'sup3r_admin_pw')")
    conn.commit()
    conn.close()

@app.before_request
def count_requests():
    REQUEST_COUNT["total"] += 1

@app.route("/")
def index():
    return jsonify(service="vulnerable-web", status="running")

# --- Vulnerability 1: SQL injection ---
@app.route("/login", methods=["POST"])
def login():
    REQUEST_COUNT["login"] += 1
    username = request.form.get("username", "")
    password = request.form.get("password", "")
    conn = sqlite3.connect("/tmp/goat.db")
    cur = conn.cursor()
    # Intentionally vulnerable: string-formatted query, not parameterized
    query = "SELECT * FROM users WHERE username = '%s' AND password = '%s'" % (username, password)
    try:
        cur.execute(query)
        row = cur.fetchone()
    except sqlite3.Error as e:
        return jsonify(error=str(e)), 500
    finally:
        conn.close()
    if row:
        return jsonify(status="success", flag="GOAT{sql1_1nj3ct10n_byp4ss3d}")
    return jsonify(status="denied"), 401

# --- Vulnerability 3: debug endpoint, no auth ---
@app.route("/debug")
def debug():
    REQUEST_COUNT["debug"] += 1
    return jsonify(env=dict(os.environ), flag="GOAT{3nv_v4rs_l34k3d_v14_d3bug}")

@app.route("/metrics")
def metrics():
    lines = [
        "# HELP goat_requests_total Total requests handled",
        "# TYPE goat_requests_total counter",
        'goat_requests_total{route="login"} ' + str(REQUEST_COUNT["login"]),
        'goat_requests_total{route="debug"} ' + str(REQUEST_COUNT["debug"]),
        'goat_requests_total{route="all"} ' + str(REQUEST_COUNT["total"]),
    ]
    return "\n".join(lines) + "\n", 200, {"Content-Type": "text/plain"}

if __name__ == "__main__":
    init_db()
    # Vulnerability 4: debug=True in production-like container
    app.run(host="0.0.0.0", port=5000, debug=True)
