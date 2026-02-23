#!/usr/bin/env bash
set -euo pipefail

# Creates a kubeconfig for a team member using a ServiceAccount + RBAC.
# Usage: ./create-kubeconfig.sh <username> [admin|viewer]

CLUSTER_NAME="homelab-cluster"
API_SERVER="https://k8s.justmael.me"
NAMESPACE="kube-system"

usage() {
  echo "Usage: $0 <username> [admin|viewer]"
  echo ""
  echo "  username   Name for the ServiceAccount and kubeconfig"
  echo "  role       admin  = cluster-admin (default)"
  echo "             viewer = read-only access"
  exit 1
}

USERNAME="${1:-}"
ROLE="${2:-admin}"

if [[ -z "$USERNAME" ]]; then
  usage
fi

if [[ "$ROLE" != "admin" && "$ROLE" != "viewer" ]]; then
  echo "Error: role must be 'admin' or 'viewer'"
  exit 1
fi

SA_NAME="team-${USERNAME}"
KUBECONFIG_FILE="${USERNAME}-kubeconfig.yaml"

# Map role to ClusterRole
if [[ "$ROLE" == "admin" ]]; then
  CLUSTER_ROLE="cluster-admin"
else
  CLUSTER_ROLE="view"
fi

echo "==> Creating ServiceAccount '${SA_NAME}' in namespace '${NAMESPACE}'..."
kubectl create serviceaccount "$SA_NAME" -n "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

echo "==> Creating ClusterRoleBinding (${SA_NAME} -> ${CLUSTER_ROLE})..."
kubectl create clusterrolebinding "${SA_NAME}-binding" \
  --clusterrole="$CLUSTER_ROLE" \
  --serviceaccount="${NAMESPACE}:${SA_NAME}" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "==> Creating long-lived token secret..."
kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: ${SA_NAME}-token
  namespace: ${NAMESPACE}
  annotations:
    kubernetes.io/service-account.name: ${SA_NAME}
type: kubernetes.io/service-account-token
EOF

echo "==> Waiting for token to be populated..."
for i in $(seq 1 10); do
  TOKEN=$(kubectl get secret "${SA_NAME}-token" -n "$NAMESPACE" -o jsonpath='{.data.token}' 2>/dev/null || true)
  if [[ -n "$TOKEN" ]]; then
    break
  fi
  sleep 1
done

if [[ -z "$TOKEN" ]]; then
  echo "Error: token was not populated after 10s"
  exit 1
fi

TOKEN=$(echo "$TOKEN" | base64 --decode)
echo "==> Generating kubeconfig -> ${KUBECONFIG_FILE}"
cat > "$KUBECONFIG_FILE" <<EOF
apiVersion: v1
kind: Config
clusters:
  - name: ${CLUSTER_NAME}
    cluster:
      server: ${API_SERVER}
      insecure-skip-tls-verify: true
contexts:
  - name: ${USERNAME}@${CLUSTER_NAME}
    context:
      cluster: ${CLUSTER_NAME}
      user: ${USERNAME}
current-context: ${USERNAME}@${CLUSTER_NAME}
users:
  - name: ${USERNAME}
    user:
      token: ${TOKEN}
EOF

chmod 600 "$KUBECONFIG_FILE"

echo ""
echo "Done! Kubeconfig written to: ${KUBECONFIG_FILE}"
echo ""
echo "Send this file to ${USERNAME}, they just need to run:"
echo "  export KUBECONFIG=~/.kube/${KUBECONFIG_FILE}"
echo "  kubectl get nodes"
