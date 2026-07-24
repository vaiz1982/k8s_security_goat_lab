Good time to do a full status check. Here's where things actually stand:

**Fully done, working, verified:**
- Scenarios 1–7 (SQLi, secrets, debug leak, SSRF, RBAC, hostPath escape, network policy) — all exploited hands-on with flags captured
- Prometheus + Grafana + Falco all deployed and running
- Falco tuned (false-positive noise suppressed)
- Repo pushed to GitHub (`vaiz1982/k8s_security_goat_lab`) — minus the workflow file

**Deferred, on purpose (fine to leave for now):**
- CI workflow (`build-push.yml`) — dropped from this push due to PAT scope, and we agreed it's not pulling its weight yet since you're building/deploying locally on the EC2 box anyway

**Not started yet:**
- **Scenario 8** — Cilium L7 NetworkPolicy + Hubble UI visual traffic graph (needs a separate `kind` cluster with Cilium as CNI — your current cluster uses default kindnet)
- **Kubeshark** — the packet-level traffic viewer, never actually installed
- **kube-bench** — CIS benchmark job, written but never run (`./scripts/run-kube-bench.sh`)

**Small loose ends:**
- `notes.md` you've been keeping locally never got formalized into a committed `CHEATSHEET.md`
- No saved Grafana dashboard yet for `goat_requests_total`/`goat_metadata_requests_total` (you built panels manually in-browser — those live in Grafana's own storage, not in git, so they won't survive a `helm uninstall`/reinstall of Grafana)
- Falco's deprecated `append: true` syntax still in place (works fine, just a future-proofing nit)

**Also — don't forget:**
- `./aws/stop.sh` when you're done for the day, so you're not paying `t3.xlarge` rates while idle

For "next time," I'd suggest picking up in this order: run `kube-bench` (quick, no new infra needed) → save the Grafana dashboard properly (export JSON, commit it) → then tackle Cilium/Hubble/Kubeshark as a dedicated session since that's the biggest remaining chunk of work.

Want me to add all of this as an actual `PROGRESS.md` file in the repo right now, so it's tracked instead of living only in this conversation?




##########################################################################


Here's your saved reference — Grafana + Prometheus access, start to finish:

**On the EC2 box** (run these, leave them running in background):
```bash
kubectl -n monitoring port-forward svc/grafana 3000:80 &
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090 &
```

**From your device** (Blink), one SSH connection carrying both tunnels:
```bash
ssh -i <your-key> -L 3000:localhost:3000 -L 9090:localhost:9090 ubuntu@<your-ec2-ip>
```

**In your browser:**
```
Grafana:    http://localhost:3000
Prometheus: http://localhost:9090
```

**Grafana login:**
```
Username: admin
Password: changeme123   (or your custom GRAFANA_ADMIN_PASSWORD)
```

**Check if a port-forward is already running (avoid the "address already in use" error):**
```bash
jobs
```

**Kill stuck port-forwards if you need a clean restart:**
```bash
kill %1 %2
```
(or `pkill -f port-forward` to kill all of them at once)

Worth saving this whole block in a notes app or as a `NOTES.md` in the project — want me to add it as an actual file in the repo (`aws/monitoring-access.md`) so it's version-controlled alongside everything else instead of living only in your notes app?














Here's a practical cheat sheet covering everything you'll likely reach for:

**Pods & debugging**
```bash
kubectl -n kubernetes-goat get pods                    # status of your goat pods
kubectl -n kubernetes-goat get pods -o wide             # + node, IP
kubectl -n kubernetes-goat logs <pod-name>               # app logs
kubectl -n kubernetes-goat describe pod <pod-name>       # events, errors, why it's stuck
kubectl -n kubernetes-goat delete pod --all               # force-recreate everything
```

**Falco**
```bash
kubectl -n falco get pods
kubectl -n falco logs -l app.kubernetes.io/name=falco -f          # live stream
kubectl -n falco logs -l app.kubernetes.io/name=falco --since=5m  # last 5 min
```

**Helm (all your installed stacks)**
```bash
helm list -A                                    # everything installed, all namespaces
helm uninstall <release> -n <namespace>          # remove one (e.g. falco -n falco)
helm upgrade <release> <chart> -n <ns> -f <values.yaml>   # apply changed values
```

**Cluster-wide**
```bash
kubectl get namespaces
kubectl get pods -A                              # every pod, every namespace
kubectl top pods -A                              # CPU/memory usage per pod (if metrics-server installed)
kubectl config get-contexts                      # which clusters you can talk to
```

**Docker**
```bash
docker images                       # what you've built
docker ps                            # running containers (usually empty here — k8s manages its own)
docker system prune -a               # reclaim disk space (careful, removes unused images)
```

**Background job management** (since you're juggling port-forwards)
```bash
jobs                    # what's running in background
kill %1                 # kill job 1
pkill -f port-forward   # kill all port-forwards at once
```

**AWS lifecycle** (from earlier)
```bash
./aws/start.sh    # resize up + boot
./aws/stop.sh     # stop + resize down
```

**Disk space** (worth checking occasionally — images/logs add up)
```bash
df -h
docker system df
```

Want me to bundle all of this into a `CHEATSHEET.md` file in the project, alongside the monitoring-access doc you asked about earlier?
