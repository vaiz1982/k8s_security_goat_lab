#!/usr/bin/env bash
set -euo pipefail

echo "== kubectl =="
if ! command -v kubectl >/dev/null 2>&1; then
  curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
  sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
  rm -f kubectl
else
  echo "kubectl already installed: $(kubectl version --client --short 2>/dev/null || true)"
fi

echo "== Helm =="
if ! command -v helm >/dev/null 2>&1; then
  curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
  chmod +x get_helm.sh
  ./get_helm.sh
  rm -f get_helm.sh
else
  echo "helm already installed: $(helm version --short)"
fi

echo "== kind =="
if ! command -v kind >/dev/null 2>&1; then
  curl -Lo ./kind "https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64"
  chmod +x ./kind
  sudo mv ./kind /usr/local/bin/kind
else
  echo "kind already installed: $(kind version)"
fi

echo "== envsubst (used by scripts/deploy.sh) =="
if ! command -v envsubst >/dev/null 2>&1; then
  sudo apt-get update -y
  sudo apt-get install -y gettext-base
fi

echo "== Creating kind cluster 'goat' (skips if it already exists) =="
if ! kind get clusters 2>/dev/null | grep -q '^goat$'; then
  kind create cluster --name goat
else
  echo "Cluster 'goat' already exists."
fi

kubectl config use-context kind-goat
kubectl cluster-info

echo ""
echo "Cluster ready. You can now run:"
echo "  ./scripts/deploy.sh"
echo "  ./scripts/install-monitoring.sh"
echo "  ./scripts/install-falco.sh"
