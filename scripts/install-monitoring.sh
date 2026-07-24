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
