#!/usr/bin/env bash
# Pushes built images to DockerHub. Run `docker login` first.
set -euo pipefail

: "${DOCKERHUB_USERNAME:?Set DOCKERHUB_USERNAME (source .env first)}"
: "${IMAGE_TAG:=latest}"

SERVICES=(vulnerable-web metadata-service)

for svc in "${SERVICES[@]}"; do
  echo "Pushing ${DOCKERHUB_USERNAME}/k8s-goat-${svc}:${IMAGE_TAG} ..."
  docker push "${DOCKERHUB_USERNAME}/k8s-goat-${svc}:${IMAGE_TAG}"
done

echo "Push complete."
