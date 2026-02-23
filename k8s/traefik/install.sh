#!/usr/bin/env bash
set -euo pipefail

# Install Traefik via Helm
helm repo add traefik https://traefik.github.io/charts
helm repo update

helm upgrade --install traefik traefik/traefik \
  --namespace traefik \
  --create-namespace \
  --values values.yaml
