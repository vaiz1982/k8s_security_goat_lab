Good moment to zoom out. Here's the honest picture.

**What you actually built and proved, hands-on, this session:**

A working Kubernetes security lab — from scratch, deployed on real infrastructure you provisioned and control (EC2 + `kind`), not a tutorial you clicked through. You personally exploited SQL injection, exfiltrated secrets via a debug endpoint, pulled fake cloud credentials via SSRF, confirmed a pod's default token had cluster-admin, read *and wrote* to the actual node filesystem from inside a container, and watched a NetworkPolicy actually change what traffic gets through — all with your own hands on the keyboard, not someone narrating it at you. Then you layered Prometheus/Grafana/Falco on top and watched your own attacks show up as real alerts and metrics, including catching and fixing a false-positive in Falco's detection rules.

**What makes it not-generic:**

Most "vulnerable-by-design" training tools (DVWA, WebGoat, the actual OWASP Kubernetes Goat) are static — you download them, click through, done. What you have is different in a few ways:

- **It's your own codebase**, not someone else's black box — every Flask app, every YAML manifest, every Falco rule is something you can read, understand, and modify, because it's ~2,000 lines you (with my help) actually wrote
- **The observability stack is integrated from day one**, not bolted on — most vuln-lab writeups skip monitoring entirely; yours has the exploit-to-alert pipeline working end to end
- **It survived real infrastructure friction** — chart deprecations (Falco's `ebpf`→`modern_ebpf`), CNI limitations (kindnet not enforcing NetworkPolicy, which you were surprised it *did*), terminal quirks (tmux, paste-mangling) — the stuff that never shows up in a polished tutorial but is 80% of what "doing security work on real infra" actually feels like
- **It's cost-engineered**, not just functionally complete — the `start.sh`/`stop.sh` resize scripts mean this isn't a lab that quietly bills you $121/month while you're not using it

**What's genuinely unique to *this* build**, versus a generic clone: the honest teaching moment in Scenario 8's design (the L7 policy that *admits* it can't stop loopback SSRF, rather than pretending it does), and the fact that every failure along the way — the false Falco alert, the silently-broken NetworkPolicy assumption, the git push rejection — became a real lesson instead of getting papered over.

Want that framed up as an actual `ABOUT.md` or portfolio-style writeup in the repo — something you could point someone else to and say "here's what this is and why"?















#####################################
#####################################










cd ~/pr
cp .env.example .env
nano .env   # fill in DOCKERHUB_USERNAME, AWS_INSTANCE_ID, etc.
source .env



######################
./scripts/build-images.sh
./scripts/deploy.sh


#######################
mv setup-cluster.sh aws/setup-cluster.sh
chmod +x aws/setup-cluster.sh
./aws/setup-cluster.sh


#######################################
./scripts/deploy.sh



#####################################
sudo chown ubuntu:ubuntu aws/setup-cluster.sh scaffold.sh
chmod +x aws/setup-cluster.sh
./aws/setup-cluster.sh

#####################################
Confirmed — `metadata-service` still reachable instantly, API server blocked. Scenario 7 fully proven: the policy is correctly scoped, not just a blanket block.

Exit the pod:
```bash
exit
```

All 7 core scenarios done and hands-on verified. Here's where you stand:

| # | Scenario | Status |
|---|---|---|
| 1 | SQL injection | ✅ flag captured |
| 2 | Hardcoded secrets | ✅ visible in /debug |
| 3 | Debug endpoint leak | ✅ flag captured |
| 4 | SSRF to metadata | ✅ flag captured |
| 5 | Cluster-admin RBAC | ✅ confirmed via token |
| 6 | Privileged/hostPath escape | ✅ confirmed read+write |
| 7 | Flat network → policy fix | ✅ before/after proven |
| 8 | Cilium L7 policy | pending — needs separate cluster |

Given you've got real momentum, next best move is standing up **Prometheus/Grafana + Falco** so you can look back at everything that just happened as data — the login brute-force alert firing off your actual SQLi attempts, the SSRF hit counter, Falco flagging your shell exec into the privileged pod. It turns what you just did manually into something you can *see*.


####################################
cd ~/pr
./scripts/install-monitoring.sh      //grafana login!!!!!!!!change passwd!!!!!!!


####################################

./scripts/install-falco.sh  //install falco!!!!!!!
kubectl -n falco get pods  // helth?

The suppression worked exactly as intended — clean output, only your two real signals fired (`Exec into privileged goat pod` + `Terminal shell in container`), and the `falcosidekick-ui` mount spam is completely gone. Falco is now tuned and quiet except for actual events.

Where you stand: all 7 scenarios exploited hands-on, Prometheus + Grafana + Falco all deployed, Falco tuned to cut noise. Solid state to check in on.
####################################


Grafana:    http://localhost:3000
Prometheus: http://localhost:9090
jobs
kill %1 %2

##################################
kubectl -n monitoring port-forward svc/grafana 3000:80 &
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090 &
ssh -i <your-key> -L 3000:localhost:3000 -L 9090:localhost:9090 ubuntu@<your-ec2-ip>









######################################

kubectl -n monitoring port-forward svc/grafana 3000:80


~$ kubectl -n monitoring port-forward svc/grafana 3000:80  //grafana outside of // 3000 just on the ec2 box just do not close it! 
Forwarding from 127.0.0.1:3000 -> 3000
Forwarding from [::1]:3000 -> 3000



ssh -i some1 -L 3000:localhost:3000 ubuntu@54.198.18.69








######################################




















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
