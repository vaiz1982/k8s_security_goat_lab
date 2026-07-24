#!/usr/bin/env bash
# Builds all vulnerable-app images and tags them for DockerHub.
# Requires: DOCKERHUB_USERNAME, IMAGE_TAG (source .env first)
set -euo pipefail

: "${DOCKERHUB_USERNAME:?Set DOCKERHUB_USERNAME (source .env first)}"
: "${IMAGE_TAG:=latest}"

SERVICES=(vulnerable-web metadata-service)

for svc in "${SERVICES[@]}"; do
  echo "Building ${DOCKERHUB_USERNAME}/k8s-goat-${svc}:${IMAGE_TAG} ..."
  docker build -t "${DOCKERHUB_USERNAME}/k8s-goat-${svc}:${IMAGE_TAG}" "docker/${svc}"
done

echo "Build complete."
