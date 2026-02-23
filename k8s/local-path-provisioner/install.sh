#!/bin/bash
set -e

echo "Installing local-path-provisioner..."

# Create namespace
kubectl apply -f namespace.yaml

# Install local-path-provisioner
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.28/deploy/local-path-storage.yaml

# Wait for deployment to be ready
echo "Waiting for local-path-provisioner to be ready..."
kubectl wait --for=condition=available --timeout=120s deployment/local-path-provisioner -n local-path-storage

# Set as default StorageClass
kubectl patch storageclass local-path -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'

echo "✓ local-path-provisioner installed and set as default StorageClass"
