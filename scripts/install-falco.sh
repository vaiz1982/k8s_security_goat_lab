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
