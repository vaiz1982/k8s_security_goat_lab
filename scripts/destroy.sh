#!/usr/bin/env bash
# Tears down the lab namespace and its ClusterRoleBinding.
set -euo pipefail
: "${NAMESPACE:=kubernetes-goat}"

kubectl delete clusterrolebinding goat-default-sa-cluster-admin --ignore-not-found
kubectl delete namespace "$NAMESPACE" --ignore-not-found

echo "Destroyed namespace '$NAMESPACE' and associated ClusterRoleBinding."
