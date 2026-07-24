#!/usr/bin/env bash
# Regenerates the full kubernetes-goat project structure and every file
# in it. Safe to re-run: existing files are left untouched unless --force
# is passed, in which case everything is overwritten from this script.
set -euo pipefail

FORCE=false
[[ "${1:-}" == "--force" ]] && FORCE=true

write_file() {
  local path="$1"
  mkdir -p "$(dirname "$path")"
  if [[ -f "$path" && "$FORCE" != "true" ]]; then
    echo "skip (exists): $path"
    return
  fi
  echo "write: $path"
  cat > "$path"
}

write_file '.env.example' << 'GOATFILE'
# Copy to .env and fill in, then `source .env` before running scripts
DOCKERHUB_USERNAME=your-dockerhub-username
IMAGE_TAG=latest
NAMESPACE=kubernetes-goat
GRAFANA_ADMIN_PASSWORD=changeme123

# EC2 lifecycle (aws/start.sh, aws/stop.sh)
AWS_REGION=us-east-1
AWS_INSTANCE_ID=i-xxxxxxxxxxxxxxxxx
RUNNING_INSTANCE_TYPE=t3.xlarge
IDLE_INSTANCE_TYPE=t3.micro
GOATFILE

write_file '.github/workflows/build-push.yml' << 'GOATFILE'
name: Build and Push Goat Images

on:
  push:
    branches: [main]
    paths:
      - "docker/**"
      - ".github/workflows/build-push.yml"
  workflow_dispatch: {}

jobs:
  build-push:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        service: [vulnerable-web, metadata-service]
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3

      - name: Login to DockerHub
        uses: docker/login-action@v3
        with:
          username: ${{ secrets.DOCKERHUB_USERNAME }}
          password: ${{ secrets.DOCKERHUB_TOKEN }}

      - name: Build and push ${{ matrix.service }}
        uses: docker/build-push-action@v5
        with:
          context: docker/${{ matrix.service }}
          push: true
          tags: |
            ${{ secrets.DOCKERHUB_USERNAME }}/k8s-goat-${{ matrix.service }}:latest
            ${{ secrets.DOCKERHUB_USERNAME }}/k8s-goat-${{ matrix.service }}:${{ github.sha }}
GOATFILE

write_file '.gitignore' << 'GOATFILE'
.env
__pycache__/
*.pyc
.DS_Store
GOATFILE

write_file 'README.md' << 'GOATFILE'
# Kubernetes Goat Lab (Custom Build)

A deliberately vulnerable Kubernetes environment for hands-on security
training. Inspired by the OWASP Kubernetes Goat project, built from scratch
for this lab with its own scenarios, plus a full observability + traffic
visualization stack layered on top.

> ⚠️ FOR ISOLATED LAB USE ONLY. Never deploy to a shared, internet-facing,
> or production cluster. Everything here is intentionally broken.

## What's included

| Layer | Tool | Purpose |
|---|---|---|
| Vulnerable apps | `vulnerable-web`, `metadata-service` | Exploitable targets (SQLi, SSRF, hardcoded secrets) |
| K8s misconfig | RBAC, privileged pods, hostPath | Cluster-level attack surface |
| Metrics | Prometheus + Grafana (kube-prometheus-stack) | See attack impact as it happens |
| Runtime detection | Falco | Alerts fire when you actually exploit something |
| Compliance | kube-bench | CIS benchmark report of the cluster |
| Traffic visualization | Kubeshark + Hubble UI | Watch the exploit traffic live |
| CI | GitHub Actions | Auto build + push images to DockerHub |

## Quick start

```bash
cp .env.example .env      # fill in DOCKERHUB_USERNAME
source .env

./scripts/build-images.sh
./scripts/push-images.sh          # optional, only if deploying from DockerHub
./scripts/deploy.sh
./scripts/install-monitoring.sh
./scripts/install-falco.sh
./scripts/install-traffic-viz.sh
```

Reset to a clean vulnerable state at any point:
```bash
./scripts/reset.sh
```

Add the runtime/compliance/traffic layers:
```bash
./scripts/run-kube-bench.sh        # CIS benchmark report
./scripts/install-traffic-viz.sh   # Kubeshark UI (packet-level)
# Hubble UI has CNI prerequisites - see traffic-viz/hubble-install.md
```

## Cost control (EC2)

If running this on your own EC2 instance rather than locally:
```bash
./aws/start.sh   # resizes up to RUNNING_INSTANCE_TYPE and boots the instance
# ... do your lab work ...
./aws/stop.sh    # stops it and resizes down to IDLE_INSTANCE_TYPE
```
See `aws/README.md` for one-time setup. This keeps you paying compute rates
only while actively using the box — storage cost is unaffected by instance
type or running state.

## CI (GitHub Actions)

`.github/workflows/build-push.yml` auto-builds and pushes both images to
DockerHub on every push to `main` that touches `docker/**`. Add these repo
secrets first:
- `DOCKERHUB_USERNAME`
- `DOCKERHUB_TOKEN` (a DockerHub access token, not your password)

See `SCENARIOS.md` for the full list of vulnerabilities and where to find
each flag. Each `docker/<service>/SOLUTIONS.md` has the exploit walkthrough
and the fix — don't open it until you've tried the scenario yourself.
GOATFILE

write_file 'SCENARIOS.md' << 'GOATFILE'
# Scenarios

| # | Scenario | Component | Category | Difficulty |
|---|---|---|---|---|
| 1 | SQL injection login bypass | vulnerable-web | Application (OWASP Top 10) | Beginner |
| 2 | Hardcoded secret in source/image | vulnerable-web | Secrets management | Beginner |
| 3 | Debug endpoint leaking env vars | vulnerable-web | Information disclosure | Beginner |
| 4 | SSRF to cloud metadata endpoint | metadata-service | Cloud/K8s attack surface | Intermediate |
| 5 | Overly permissive RBAC (cluster-admin binding) | insecure-rbac.yaml | K8s RBAC | Intermediate |
| 6 | Privileged pod + hostPath mount (node escape) | vulnerable-web-deployment.yaml | Container escape | Advanced |
| 7 | No NetworkPolicy (flat network) | whole namespace | Network segmentation | Intermediate |
| 8 | L7-aware policy with Cilium — and its limits (loopback SSRF) | cilium/ | Network segmentation, eBPF | Advanced |

Flags are embedded in each vulnerable service's responses once exploited
successfully. Full walkthroughs live in `docker/<service>/SOLUTIONS.md`.
GOATFILE

write_file 'aws/README.md' << 'GOATFILE'
# EC2 lifecycle scripts

Two scripts that resize + start / stop + resize your lab instance, so you
only pay `t3.xlarge` compute rates while actually running the lab, and
`t3.micro` rates (or fully stopped = $0 compute) the rest of the time.

Storage (EBS) cost is unaffected by instance type - it's billed on GB
regardless of whether the instance is running, stopped, t3.micro, or
t3.xlarge. Resizing only changes the compute rate.

## One-time setup

1. Install AWS CLI and configure credentials (`aws configure`).
2. Launch your instance once manually (Ubuntu 22.04 LTS or Amazon Linux
   2023 AMI, 50GB gp3), note its Instance ID.
3. Fill these into `.env`:
   ```
   AWS_REGION=us-east-1
   AWS_INSTANCE_ID=i-xxxxxxxxxxxxxxxxx
   RUNNING_INSTANCE_TYPE=t3.xlarge
   IDLE_INSTANCE_TYPE=t3.micro
   ```

## Usage

```bash
source .env
./aws/start.sh   # resizes to RUNNING_INSTANCE_TYPE, starts, prints public IP
# ... do your lab work, ssh in, run the goat scripts ...
./aws/stop.sh    # stops, then resizes to IDLE_INSTANCE_TYPE
```

`start.sh` and `stop.sh` are idempotent - safe to run even if the instance
is already in the target state.
GOATFILE

write_file 'aws/start.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Resizes the lab instance up to RUNNING_INSTANCE_TYPE and starts it.
# Prints the public IP once it's reachable.
set -euo pipefail

: "${AWS_REGION:?Set AWS_REGION (source .env first)}"
: "${AWS_INSTANCE_ID:?Set AWS_INSTANCE_ID (source .env first)}"
: "${RUNNING_INSTANCE_TYPE:=t3.xlarge}"

state() {
  aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$AWS_INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].State.Name' \
    --output text
}

current_state="$(state)"
echo "Current state: $current_state"

if [[ "$current_state" == "running" ]]; then
  echo "Already running."
else
  if [[ "$current_state" != "stopped" ]]; then
    echo "Instance is in '$current_state' state - waiting for it to fully stop first..."
    aws ec2 wait instance-stopped --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID"
  fi

  current_type="$(aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$AWS_INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].InstanceType' \
    --output text)"

  if [[ "$current_type" != "$RUNNING_INSTANCE_TYPE" ]]; then
    echo "Resizing $current_type -> $RUNNING_INSTANCE_TYPE ..."
    aws ec2 modify-instance-attribute \
      --region "$AWS_REGION" \
      --instance-id "$AWS_INSTANCE_ID" \
      --instance-type "{\"Value\": \"$RUNNING_INSTANCE_TYPE\"}"
  else
    echo "Already sized as $RUNNING_INSTANCE_TYPE."
  fi

  echo "Starting instance..."
  aws ec2 start-instances --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID" >/dev/null
  aws ec2 wait instance-running --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID"
fi

public_ip="$(aws ec2 describe-instances \
  --region "$AWS_REGION" \
  --instance-ids "$AWS_INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' \
  --output text)"

echo ""
echo "Instance running as $RUNNING_INSTANCE_TYPE."
echo "Public IP: $public_ip"
echo "SSH: ssh ubuntu@${public_ip}"
GOATFILE
chmod +x 'aws/start.sh' 2>/dev/null || true

write_file 'aws/stop.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Stops the lab instance and resizes it down to IDLE_INSTANCE_TYPE.
# Storage cost is unaffected by this - only compute billing stops.
set -euo pipefail

: "${AWS_REGION:?Set AWS_REGION (source .env first)}"
: "${AWS_INSTANCE_ID:?Set AWS_INSTANCE_ID (source .env first)}"
: "${IDLE_INSTANCE_TYPE:=t3.micro}"

state() {
  aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$AWS_INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].State.Name' \
    --output text
}

current_state="$(state)"
echo "Current state: $current_state"

if [[ "$current_state" == "running" ]]; then
  echo "Stopping instance..."
  aws ec2 stop-instances --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID" >/dev/null
  aws ec2 wait instance-stopped --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID"
elif [[ "$current_state" != "stopped" ]]; then
  echo "Instance is in transitional state '$current_state' - waiting..."
  aws ec2 wait instance-stopped --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID"
fi

current_type="$(aws ec2 describe-instances \
  --region "$AWS_REGION" \
  --instance-ids "$AWS_INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].InstanceType' \
  --output text)"

if [[ "$current_type" != "$IDLE_INSTANCE_TYPE" ]]; then
  echo "Resizing $current_type -> $IDLE_INSTANCE_TYPE (idle rate) ..."
  aws ec2 modify-instance-attribute \
    --region "$AWS_REGION" \
    --instance-id "$AWS_INSTANCE_ID" \
    --instance-type "{\"Value\": \"$IDLE_INSTANCE_TYPE\"}"
else
  echo "Already sized as $IDLE_INSTANCE_TYPE."
fi

echo ""
echo "Instance stopped. Compute billing is now \$0/hr until next start.sh."
echo "EBS storage cost continues regardless of instance type or state."
GOATFILE
chmod +x 'aws/stop.sh' 2>/dev/null || true

write_file 'cilium/README.md' << 'GOATFILE'
# Scenario 8: L7-aware network policy with Cilium

Requires Cilium as the cluster CNI (see `traffic-viz/hubble-install.md` for
getting Cilium running). Once it's up:

```bash
kubectl apply -f cilium/l7-vulnerable-web-egress.yaml
kubectl apply -f cilium/l7-metadata-service-ingress.yaml
```

## Try it

1. Confirm normal use still works:
   ```
   curl "http://<vulnerable-web-host>:5000/"
   ```
2. From vulnerable-web's pod, try to reach something outside the allowed
   set (should now be blocked, visible live in Hubble UI as a dropped flow):
   ```
   kubectl exec -n kubernetes-goat deploy/vulnerable-web -- \
     curl -m 3 http://example.com
   ```
3. Re-run the SSRF from `docker/metadata-service/SOLUTIONS.md` — it will
   still succeed, because it's a loopback call inside the metadata-service
   pod itself. Watch this in Hubble UI too: you won't see a flow for it at
   all, because loopback traffic never leaves the pod's network namespace.
   That's the point — it's a visible demonstration of what network policy
   can and can't do. The real fix is in `docker/metadata-service/app.py`
   (allow-list destinations before calling `urlopen`).

## Cleanup
```bash
kubectl delete -f cilium/l7-vulnerable-web-egress.yaml -f cilium/l7-metadata-service-ingress.yaml
```
GOATFILE

write_file 'cilium/l7-metadata-service-ingress.yaml' << 'GOATFILE'
# Scenario 8b: L7-aware ingress restriction on metadata-service using Cilium.
# Only vulnerable-web may call GET /fetch; nothing may reach /internal/*
# from outside the pod's own network namespace.
#
# IMPORTANT TEACHING POINT: this does NOT fully close the SSRF. The exploit
# calls http://localhost:5001/internal/... from *inside* the same pod -
# loopback traffic never traverses the pod network, so Cilium (or any
# NetworkPolicy) cannot see or block it. Try it after applying this policy:
# the SSRF still works. This is intentional - it demonstrates that network
# policy reduces blast radius (nobody else can reach /internal/* directly)
# but does NOT substitute for the real fix, which is allow-listing
# destination URLs in application code (see docker/metadata-service/SOLUTIONS.md).
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: metadata-service-l7-ingress
  namespace: kubernetes-goat
spec:
  endpointSelector:
    matchLabels:
      app: metadata-service
  ingress:
    - fromEndpoints:
        - matchLabels:
            app: vulnerable-web
      toPorts:
        - ports:
            - port: "5001"
              protocol: TCP
          rules:
            http:
              - method: "GET"
                path: "/fetch"
              - method: "GET"
                path: "/metrics"
GOATFILE

write_file 'cilium/l7-vulnerable-web-egress.yaml' << 'GOATFILE'
# Scenario 8a: L7-aware egress lockdown on vulnerable-web using Cilium.
# Even though vulnerable-web is privileged/hostPath-mounted (a deliberately
# broken pod), we can still starve it of *network* blast radius: only allow
# it to call metadata-service's /fetch endpoint and DNS. This blocks it
# being used as a pivot/scanner against the rest of the cluster or internet,
# independent of the app-layer bugs.
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: vulnerable-web-l7-egress
  namespace: kubernetes-goat
spec:
  endpointSelector:
    matchLabels:
      app: vulnerable-web
  egress:
    - toEndpoints:
        - matchLabels:
            app: metadata-service
      toPorts:
        - ports:
            - port: "5001"
              protocol: TCP
          rules:
            http:
              - method: "GET"
                path: "/fetch"
    - toEndpoints:
        - matchLabels:
            k8s-app: kube-dns
          namespaceLabels:
            kubernetes.io/metadata.name: kube-system
      toPorts:
        - ports:
            - port: "53"
              protocol: UDP
            - port: "53"
              protocol: TCP
GOATFILE

write_file 'docker/metadata-service/Dockerfile' << 'GOATFILE'
FROM python:3.11-slim
WORKDIR /app
RUN pip install --no-cache-dir flask
COPY app.py .
EXPOSE 5001
CMD ["python", "app.py"]
GOATFILE

write_file 'docker/metadata-service/SOLUTIONS.md' << 'GOATFILE'
# metadata-service — Walkthrough & Fixes

## SSRF to internal metadata endpoint
The service fetches whatever URL you give it, server-side, with no
allow-list. This mirrors a very common real cloud/k8s vulnerability class.

Exploit:
```
curl "http://<host>:5001/fetch?url=http://localhost:5001/internal/latest/meta-data/iam/security-credentials"
```
The service, running inside the cluster, reaches the "metadata" endpoint on
your behalf and returns fake IAM-style credentials plus the flag. In a real
cloud environment this pattern is how attackers steal instance/pod IAM
credentials through an SSRF bug in an unrelated feature (e.g. an image
fetcher, webhook tester, or PDF renderer).

Fix:
- Allow-list outbound destinations, block link-local/internal ranges
  (169.254.0.0/16, RFC1918, cluster-internal DNS) at the app layer.
- Use IMDSv2 / metadata hop-limit protections at the cloud layer.
- Apply a NetworkPolicy denying egress from this pod to node/metadata IPs.
GOATFILE

write_file 'docker/metadata-service/app.py' << 'GOATFILE'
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
GOATFILE

write_file 'docker/vulnerable-web/Dockerfile' << 'GOATFILE'
FROM python:3.11-slim
WORKDIR /app
RUN pip install --no-cache-dir flask
COPY app.py .
EXPOSE 5000
# Intentionally running as root (no USER directive) - part of the lab
CMD ["python", "app.py"]
GOATFILE

write_file 'docker/vulnerable-web/SOLUTIONS.md' << 'GOATFILE'
# vulnerable-web — Walkthrough & Fixes

## 1. SQL injection login bypass
Exploit:
```
curl -X POST http://<host>:5000/login \
  -d "username=admin' -- " -d "password=anything"
```
The trailing comment marker skips the password check. Response includes the flag.

Fix: use parameterized queries —
`cur.execute("SELECT * FROM users WHERE username=? AND password=?", (username, password))`

## 2. Hardcoded secrets
`SECRET_KEY` and `DB_PASSWORD` are baked into the image, visible via
`docker history`, image layer inspection, or source review.

Fix: inject via Kubernetes Secret + env var (or better, an external secret
manager), never bake into source/image layers.

## 3. Debug endpoint leaking environment
```
curl http://<host>:5000/debug
```
Returns every env var, including anything injected by Kubernetes. Flag included.

Fix: remove debug/introspection endpoints entirely before shipping, or gate
behind auth + internal-only network policy.

## 4. Flask debug mode
With debug mode on, an unhandled exception can expose the interactive
debugger, which allows arbitrary code execution if reachable.

Fix: disable debug mode in any non-local environment, always.
GOATFILE

write_file 'docker/vulnerable-web/app.py' << 'GOATFILE'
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
GOATFILE

write_file 'falco/falco-values.yaml' << 'GOATFILE'
# Helm values for falcosecurity/falco
driver:
  kind: ebpf

falcosidekick:
  enabled: true
  webui:
    enabled: true   # gives you a small web UI listing live alerts

customRules:
  goat-rules.yaml: |-
    - rule: Shell spawned in Goat namespace
      desc: Detect an interactive shell spawned inside kubernetes-goat pods
      condition: >
        spawned_process and container and
        k8s.ns.name = "kubernetes-goat" and
        proc.name in (bash, sh, zsh)
      output: >
        Shell spawned in goat lab (user=%user.name pod=%k8s.pod.name
        container=%container.name cmd=%proc.cmdline)
      priority: WARNING
      tags: [goat, shell]

    - rule: Exec into privileged Goat pod
      desc: Detect exec/attach into the privileged vulnerable-web pod
      condition: >
        spawned_process and container and
        k8s.pod.name startswith "vulnerable-web" and
        proc.pname = "runc"
      output: >
        Exec into privileged goat pod (pod=%k8s.pod.name proc=%proc.name
        cmdline=%proc.cmdline)
      priority: CRITICAL
      tags: [goat, privilege-escalation]

    - rule: hostPath write from Goat pod
      desc: Detect writes to the mounted host filesystem from vulnerable-web
      condition: >
        open_write and container and
        k8s.pod.name startswith "vulnerable-web" and
        fd.name startswith "/host"
      output: >
        Write to host filesystem via hostPath mount (pod=%k8s.pod.name
        file=%fd.name)
      priority: CRITICAL
      tags: [goat, container-escape]
GOATFILE

write_file 'k8s-manifests/insecure-rbac.yaml' << 'GOATFILE'
# Scenario 5: overly permissive RBAC. This binds the *default* service
# account in the namespace to cluster-admin - meaning any pod running as
# the default SA (i.e. most pods that don't specify one) can act as a
# full cluster administrator via its mounted token.
apiVersion: v1
kind: ServiceAccount
metadata:
  name: default
  namespace: kubernetes-goat
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: goat-default-sa-cluster-admin
subjects:
  - kind: ServiceAccount
    name: default
    namespace: kubernetes-goat
roleRef:
  kind: ClusterRole
  name: cluster-admin
  apiGroup: rbac.authorization.k8s.io
GOATFILE

write_file 'k8s-manifests/metadata-service-deployment.yaml' << 'GOATFILE'
# Scenario 4: SSRF-vulnerable service reachable cluster-internally
apiVersion: apps/v1
kind: Deployment
metadata:
  name: metadata-service
  namespace: kubernetes-goat
spec:
  replicas: 1
  selector:
    matchLabels:
      app: metadata-service
  template:
    metadata:
      labels:
        app: metadata-service
    spec:
      containers:
        - name: metadata-service
          image: ${DOCKERHUB_USERNAME}/k8s-goat-metadata-service:${IMAGE_TAG}
          ports:
            - containerPort: 5001
---
apiVersion: v1
kind: Service
metadata:
  name: metadata-service
  namespace: kubernetes-goat
  labels:
    app: metadata-service
spec:
  type: ClusterIP
  selector:
    app: metadata-service
  ports:
    - name: http
      port: 5001
      targetPort: 5001
GOATFILE

write_file 'k8s-manifests/namespace.yaml' << 'GOATFILE'
apiVersion: v1
kind: Namespace
metadata:
  name: kubernetes-goat
  labels:
    purpose: security-training
    warning: intentionally-vulnerable
GOATFILE

write_file 'k8s-manifests/network-policy-fixed.yaml' << 'GOATFILE'
# Scenario 7 remediation (apply AFTER you've explored the flat network).
# Restricts vulnerable-web to only receive ingress from within the
# namespace and only egress to metadata-service + DNS.
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: restrict-vulnerable-web
  namespace: kubernetes-goat
spec:
  podSelector:
    matchLabels:
      app: vulnerable-web
  policyTypes:
    - Ingress
    - Egress
  ingress:
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kubernetes-goat
  egress:
    - to:
        - podSelector:
            matchLabels:
              app: metadata-service
    - ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
GOATFILE

write_file 'k8s-manifests/vulnerable-web-deployment.yaml' << 'GOATFILE'
# Scenario 6: privileged pod + hostPath mount -> node compromise / escape
apiVersion: apps/v1
kind: Deployment
metadata:
  name: vulnerable-web
  namespace: kubernetes-goat
spec:
  replicas: 1
  selector:
    matchLabels:
      app: vulnerable-web
  template:
    metadata:
      labels:
        app: vulnerable-web
    spec:
      containers:
        - name: vulnerable-web
          image: ${DOCKERHUB_USERNAME}/k8s-goat-vulnerable-web:${IMAGE_TAG}
          ports:
            - containerPort: 5000
          env:
            - name: DB_PASSWORD
              value: "P@ssw0rd123!"   # plaintext env, not a Secret - intentional
          securityContext:
            privileged: true          # intentional: full node access
            runAsUser: 0
          volumeMounts:
            - name: host-root
              mountPath: /host
          # no resource limits set - intentional (DoS surface)
      volumes:
        - name: host-root
          hostPath:
            path: /
            type: Directory
---
apiVersion: v1
kind: Service
metadata:
  name: vulnerable-web
  namespace: kubernetes-goat
  labels:
    app: vulnerable-web
spec:
  type: NodePort
  selector:
    app: vulnerable-web
  ports:
    - name: http
      port: 5000
      targetPort: 5000
      nodePort: 30500
GOATFILE

write_file 'kube-bench/job.yaml' << 'GOATFILE'
# Runs the CIS Kubernetes Benchmark against the cluster and dumps results
# to `kubectl logs`. Node type is auto-detected in most cases; override
# with --benchmark if kube-bench misdetects your distro (e.g. eks/gke/aks).
apiVersion: batch/v1
kind: Job
metadata:
  name: kube-bench
  namespace: kubernetes-goat
spec:
  template:
    spec:
      hostPID: true
      containers:
        - name: kube-bench
          image: aquasec/kube-bench:latest
          command: ["kube-bench", "run", "--targets", "node,policies"]
          volumeMounts:
            - name: var-lib-kubelet
              mountPath: /var/lib/kubelet
              readOnly: true
            - name: etc-systemd
              mountPath: /etc/systemd
              readOnly: true
            - name: etc-kubernetes
              mountPath: /etc/kubernetes
              readOnly: true
      restartPolicy: Never
      volumes:
        - name: var-lib-kubelet
          hostPath:
            path: /var/lib/kubelet
        - name: etc-systemd
          hostPath:
            path: /etc/systemd
        - name: etc-kubernetes
          hostPath:
            path: /etc/kubernetes
  backoffLimit: 1
GOATFILE

write_file 'monitoring/alertmanager-rules.yaml' << 'GOATFILE'
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: goat-attack-detection
  namespace: kubernetes-goat
  labels:
    release: kube-prometheus-stack
spec:
  groups:
    - name: goat-attack-detection
      rules:
        - alert: SuspiciousLoginAttemptRate
          expr: rate(goat_requests_total{route="login"}[1m]) > 2
          for: 30s
          labels:
            severity: warning
          annotations:
            summary: "High rate of /login attempts on vulnerable-web"
            description: "Possible SQLi brute force or automated exploitation in progress."
        - alert: SSRFMetadataHit
          expr: increase(goat_metadata_requests_total{route="metadata_hit"}[5m]) > 0
          for: 0m
          labels:
            severity: critical
          annotations:
            summary: "Internal metadata endpoint was reached"
            description: "metadata-service's internal endpoint was hit - almost certainly via the /fetch SSRF."
GOATFILE

write_file 'monitoring/grafana-values.yaml' << 'GOATFILE'
# Helm values for grafana/grafana
adminUser: admin
adminPassword: ${GRAFANA_ADMIN_PASSWORD}

service:
  type: ClusterIP

datasources:
  datasources.yaml:
    apiVersion: 1
    datasources:
      - name: Prometheus
        type: prometheus
        url: http://kube-prometheus-stack-prometheus.monitoring.svc:9090
        access: proxy
        isDefault: true

dashboardProviders:
  dashboardproviders.yaml:
    apiVersion: 1
    providers:
      - name: default
        orgId: 1
        folder: ""
        type: file
        disableDeletion: false
        editable: true
        options:
          path: /var/lib/grafana/dashboards/default

dashboards:
  default:
    kubernetes-cluster:
      gnetId: 7249
      revision: 1
      datasource: Prometheus
GOATFILE

write_file 'monitoring/prometheus-values.yaml' << 'GOATFILE'
# Helm values for prometheus-community/kube-prometheus-stack
# Minimal overrides - scoped for a training lab, not HA/production sizing
prometheus:
  prometheusSpec:
    serviceMonitorSelectorNilUsesHelmValues: false
    podMonitorSelectorNilUsesHelmValues: false
    retention: 3d
    resources:
      requests:
        cpu: 100m
        memory: 256Mi

alertmanager:
  enabled: true

grafana:
  enabled: false   # deployed separately via grafana-values.yaml for clarity
GOATFILE

write_file 'monitoring/servicemonitor-vulnerable-apps.yaml' << 'GOATFILE'
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: goat-vulnerable-apps
  namespace: kubernetes-goat
  labels:
    release: kube-prometheus-stack
spec:
  namespaceSelector:
    matchNames:
      - kubernetes-goat
  selector:
    matchExpressions:
      - key: app
        operator: In
        values: [vulnerable-web, metadata-service]
  endpoints:
    - port: http
      path: /metrics
      interval: 15s
GOATFILE

write_file 'scripts/build-images.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Builds all vulnerable-app images and tags them for DockerHub.
# Requires: DOCKERHUB_USERNAME, IMAGE_TAG (source .env first)
set -euo pipefail

: "${DOCKERHUB_USERNAME:?Set DOCKERHUB_USERNAME (source .env first)}"
: "${IMAGE_TAG:=latest}"

SERVICES=(vulnerable-web metadata-service)

for svc in "${SERVICES[@]}"; do
  echo "Building ${DOCKERHUB_USERNAME}/k8s-goat-${svc}:${IMAGE_TAG} ..."
  docker build -t "${DOCKERHUB_USERNAME}/k8s-goat-${svc}:${IMAGE_TAG}" "docker/${svc}"
done

echo "Build complete."
GOATFILE
chmod +x 'scripts/build-images.sh' 2>/dev/null || true

write_file 'scripts/deploy.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Deploys the vulnerable apps + k8s misconfig scenarios to the cluster
# currently set in your kubeconfig context. Substitutes ${DOCKERHUB_USERNAME}
# and ${IMAGE_TAG} into the manifests before applying.
set -euo pipefail

: "${DOCKERHUB_USERNAME:?Set DOCKERHUB_USERNAME (source .env first)}"
: "${IMAGE_TAG:=latest}"
: "${NAMESPACE:=kubernetes-goat}"

echo "Deploying to context: $(kubectl config current-context)"
read -rp "Continue? (y/N) " confirm
[[ "$confirm" == "y" ]] || { echo "Aborted."; exit 1; }

kubectl apply -f k8s-manifests/namespace.yaml

for f in k8s-manifests/vulnerable-web-deployment.yaml k8s-manifests/metadata-service-deployment.yaml; do
  envsubst < "$f" | kubectl apply -f -
done

kubectl apply -f k8s-manifests/insecure-rbac.yaml

echo "Deployed. Waiting for pods to be ready..."
kubectl -n "$NAMESPACE" wait --for=condition=available --timeout=120s deployment --all || true
kubectl -n "$NAMESPACE" get pods -o wide

echo ""
echo "NOTE: NetworkPolicy is intentionally NOT applied yet (Scenario 7)."
echo "Apply k8s-manifests/network-policy-fixed.yaml once you're ready for the remediation demo."
GOATFILE
chmod +x 'scripts/deploy.sh' 2>/dev/null || true

write_file 'scripts/destroy.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Tears down the lab namespace and its ClusterRoleBinding.
set -euo pipefail
: "${NAMESPACE:=kubernetes-goat}"

kubectl delete clusterrolebinding goat-default-sa-cluster-admin --ignore-not-found
kubectl delete namespace "$NAMESPACE" --ignore-not-found

echo "Destroyed namespace '$NAMESPACE' and associated ClusterRoleBinding."
GOATFILE
chmod +x 'scripts/destroy.sh' 2>/dev/null || true

write_file 'scripts/install-falco.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Installs Falco with custom rules that fire on exploitation of this lab
# (shell spawn, exec into privileged pod, hostPath write).
set -euo pipefail

helm repo add falcosecurity https://falcosecurity.github.io/charts
helm repo update

helm upgrade --install falco falcosecurity/falco \
  --namespace falco --create-namespace \
  -f falco/falco-values.yaml

echo ""
echo "Falco alerts: kubectl -n falco logs -l app.kubernetes.io/name=falco -f"
echo "Falcosidekick UI: kubectl -n falco port-forward svc/falco-falcosidekick-ui 2802:2802"
GOATFILE
chmod +x 'scripts/install-falco.sh' 2>/dev/null || true

write_file 'scripts/install-monitoring.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Installs kube-prometheus-stack (Prometheus + Alertmanager) and Grafana,
# then wires up the ServiceMonitor + alert rules for the goat apps.
set -euo pipefail
: "${GRAFANA_ADMIN_PASSWORD:=changeme123}"

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace \
  -f monitoring/prometheus-values.yaml

helm upgrade --install grafana grafana/grafana \
  --namespace monitoring \
  --set adminPassword="${GRAFANA_ADMIN_PASSWORD}" \
  -f <(envsubst < monitoring/grafana-values.yaml)

kubectl apply -f monitoring/servicemonitor-vulnerable-apps.yaml
kubectl apply -f monitoring/alertmanager-rules.yaml

echo ""
echo "Grafana:   kubectl -n monitoring port-forward svc/grafana 3000:80"
echo "Prometheus: kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090"
echo "Login: admin / ${GRAFANA_ADMIN_PASSWORD}"
GOATFILE
chmod +x 'scripts/install-monitoring.sh' 2>/dev/null || true

write_file 'scripts/install-traffic-viz.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Installs Kubeshark (packet-level) traffic visualizer.
# Hubble UI has cluster-CNI prerequisites - see traffic-viz/hubble-install.md
# and run those steps manually rather than from this script.
set -euo pipefail
: "${NAMESPACE:=kubernetes-goat}"

if ! command -v kubeshark >/dev/null 2>&1; then
  echo "Installing kubeshark CLI..."
  curl -Ls https://kubeshark.co/install | sh
fi

echo "Starting kubeshark tap on namespace ${NAMESPACE}..."
echo "This opens a browser UI at http://localhost:8899"
kubeshark tap -n "$NAMESPACE"
GOATFILE
chmod +x 'scripts/install-traffic-viz.sh' 2>/dev/null || true

write_file 'scripts/push-images.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Pushes built images to DockerHub. Run `docker login` first.
set -euo pipefail

: "${DOCKERHUB_USERNAME:?Set DOCKERHUB_USERNAME (source .env first)}"
: "${IMAGE_TAG:=latest}"

SERVICES=(vulnerable-web metadata-service)

for svc in "${SERVICES[@]}"; do
  echo "Pushing ${DOCKERHUB_USERNAME}/k8s-goat-${svc}:${IMAGE_TAG} ..."
  docker push "${DOCKERHUB_USERNAME}/k8s-goat-${svc}:${IMAGE_TAG}"
done

echo "Push complete."
GOATFILE
chmod +x 'scripts/push-images.sh' 2>/dev/null || true

write_file 'scripts/reset.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Full reset: destroy then redeploy a clean vulnerable state.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

"$DIR/destroy.sh"
echo "Waiting for namespace termination..."
while kubectl get namespace "${NAMESPACE:-kubernetes-goat}" >/dev/null 2>&1; do
  sleep 2
done
"$DIR/deploy.sh"
GOATFILE
chmod +x 'scripts/reset.sh' 2>/dev/null || true

write_file 'scripts/run-kube-bench.sh' << 'GOATFILE'
#!/usr/bin/env bash
# Runs the CIS Kubernetes Benchmark job and prints the report.
set -euo pipefail
: "${NAMESPACE:=kubernetes-goat}"

kubectl delete job kube-bench -n "$NAMESPACE" --ignore-not-found
kubectl apply -f kube-bench/job.yaml

echo "Waiting for kube-bench job to complete..."
kubectl wait --for=condition=complete --timeout=120s job/kube-bench -n "$NAMESPACE"

echo ""
echo "=== CIS Benchmark Report ==="
kubectl logs job/kube-bench -n "$NAMESPACE"
GOATFILE
chmod +x 'scripts/run-kube-bench.sh' 2>/dev/null || true

write_file 'traffic-viz/hubble-install.md' << 'GOATFILE'
# Hubble UI — service map / flow graph

Shows a live animated graph of which pods/services are talking to which -
better for visualizing lateral movement and blast radius than for reading
individual payloads.

> Requires Cilium as the cluster's CNI. If your cluster uses a different
> CNI (e.g. kindnet on plain `kind`, or your cloud provider's default),
> you'll need to install Cilium alongside/replacing it, or run this on a
> fresh `kind` cluster created with Cilium as the CNI. This is the one
> component in this lab that isn't "just apply a manifest."

## Fresh kind cluster with Cilium (recommended path)

1. Create a kind cluster config file `kind-config.yaml`:
```
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  disableDefaultCNI: true
```

2. Create the cluster and install Cilium:
```
kind create cluster --name goat --config kind-config.yaml

cilium install --version 1.16.0 \
  --set hubble.relay.enabled=true \
  --set hubble.ui.enabled=true

cilium status --wait
```

## Existing Cilium cluster
```
cilium hubble enable --ui
```

## Open the UI
```
cilium hubble ui
```
This opens a browser showing the live service map. Filter by namespace
`kubernetes-goat` to watch traffic between vulnerable-web, metadata-service,
and anything you exec into.

## Cleanup
```
cilium hubble disable
```
GOATFILE

write_file 'traffic-viz/kubeshark-install.md' << 'GOATFILE'
# Kubeshark — packet-level traffic UI

Shows live HTTP/gRPC/DNS traffic between pods, request/response bodies
included. Best for watching the actual exploit payloads hit the goat pods.

## Install (CLI method, easiest)
```
curl -Ls https://kubeshark.co/install | sh
kubeshark tap -n kubernetes-goat
```
This opens a browser UI (default http://localhost:8899) showing live
traffic in the namespace. Leave it running in one terminal while you run
exploits from another.

## Install (Helm method, if you want it persistent in-cluster)
```
helm repo add kubeshark https://helm.kubeshark.co
helm repo update
helm install kubeshark kubeshark/kubeshark \
  --namespace kubeshark --create-namespace \
  --set tap.namespaces="{kubernetes-goat}"
kubectl port-forward -n kubeshark svc/kubeshark-front 8899:80
```

## What to look for
- Run the SQLi curl from `docker/vulnerable-web/SOLUTIONS.md` and watch the
  raw POST body and response appear in Kubeshark in real time.
- Run the SSRF curl against metadata-service and watch the internal
  request/response pair Kubeshark captures — the "hop" the app makes on
  your behalf is visible even though you never touched that endpoint
  directly.

## Cleanup
```
kubeshark clean          # CLI method
helm uninstall kubeshark -n kubeshark   # Helm method
```
GOATFILE

echo ""
echo "Scaffold complete. 39 files processed (use --force to overwrite existing)."
