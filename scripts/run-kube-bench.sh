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
