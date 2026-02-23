#!/usr/bin/env bash
set -euo pipefail

# Syncs Cloudflare DNS routes from the cloudflared configmap and Traefik IngressRoutes.
# Reads all hostnames and creates CNAME records pointing to the tunnel.
#
# Usage: ./sync-dns-routes.sh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
K8S_DIR="${SCRIPT_DIR}/.."
CONFIGMAP="${K8S_DIR}/cloudflared/configmap.yaml"
TUNNEL_ID="821573bf-098d-49d9-a3d3-0b80a741b137"

if [[ ! -f "$CONFIGMAP" ]]; then
  echo "Error: $CONFIGMAP not found"
  exit 1
fi

# Collect hostnames from cloudflared configmap (skip wildcards)
HOSTNAMES=$(grep 'hostname:' "$CONFIGMAP" | sed 's/.*hostname:[[:space:]]*"*\([^"]*\)"*/\1/' | grep -v '\*')

# Collect hostnames from Traefik IngressRoutes (Host(`...`))
INGRESSROUTE_HOSTS=$(grep -r 'Host(' "$K8S_DIR" --include='*.yaml' --include='*.yml' \
  | sed 's/.*Host(`\([^`]*\)`).*/\1/' \
  | grep -v 'Host(' || true)

# Collect hostnames from Traefik values.yaml (matchRule)
MATCHRULE_HOSTS=$(grep 'matchRule:' "$K8S_DIR"/traefik/values.yaml 2>/dev/null \
  | sed 's/.*Host(`\([^`]*\)`).*/\1/' \
  | grep -v 'matchRule:' || true)

# Merge and deduplicate
ALL_HOSTNAMES=$(echo -e "${HOSTNAMES}\n${INGRESSROUTE_HOSTS}\n${MATCHRULE_HOSTS}" | sort -u | grep -v '^$')

if [[ -z "$ALL_HOSTNAMES" ]]; then
  echo "No hostnames found"
  exit 0
fi

echo "Syncing DNS routes for tunnel ${TUNNEL_ID}..."
echo ""

for hostname in $ALL_HOSTNAMES; do
  echo "==> ${hostname}"
  cloudflared tunnel route dns "$TUNNEL_ID" "$hostname" 2>&1 || true
done

echo ""
echo "Done."
