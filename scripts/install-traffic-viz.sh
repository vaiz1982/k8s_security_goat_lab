#!/usr/bin/env bash
# Installs Kubeshark (packet-level) traffic visualizer.
# Hubble UI has cluster-CNI prerequisites - see traffic-viz/hubble-install.md
# and run those steps manually rather than from this script.
set -euo pipefail
: "${NAMESPACE:=kubernetes-goat}"

if ! command -v kubeshark >/dev/null 2>&1; then
  echo "Installing kubeshark CLI..."
  curl -Ls https://kubeshark.co/install | sh
fi

echo "Starting kubeshark tap on namespace ${NAMESPACE}..."
echo "This opens a browser UI at http://localhost:8899"
kubeshark tap -n "$NAMESPACE"
