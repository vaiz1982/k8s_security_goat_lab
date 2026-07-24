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
