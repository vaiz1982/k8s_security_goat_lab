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
