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
