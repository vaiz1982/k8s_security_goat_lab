#!/usr/bin/env bash
# Full reset: destroy then redeploy a clean vulnerable state.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

"$DIR/destroy.sh"
echo "Waiting for namespace termination..."
while kubectl get namespace "${NAMESPACE:-kubernetes-goat}" >/dev/null 2>&1; do
  sleep 2
done
"$DIR/deploy.sh"
