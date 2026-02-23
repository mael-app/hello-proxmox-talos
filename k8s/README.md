# Kubernetes Cluster

Kubernetes manifests and scripts for the homelab Talos cluster, exposed via Cloudflare Tunnel.

## Prerequisites

- `kubectl` with admin access to the cluster (Talos kubeconfig via local network)
- `cloudflared` CLI (only needed for tunnel management, not for kubectl access)

## Team Access (kubeconfig)

Team members access the cluster through `https://k8s.justmael.me` — no VPN or extra tooling required.

### Generate a kubeconfig

Run the script **from a machine with direct access to the cluster** (local network):

```bash
# Make sure your KUBECONFIG points to the Talos admin kubeconfig
export KUBECONFIG=~/.talos/kubeconfig

# Create an admin kubeconfig
./k8s/scripts/create-kubeconfig.sh alice admin

# Create a read-only kubeconfig
./k8s/scripts/create-kubeconfig.sh bob viewer
```

This outputs a `<username>-kubeconfig.yaml` file. Send it to the team member.

### Use the kubeconfig

The team member just needs `kubectl`:

```bash
export KUBECONFIG=~/path/to/alice-kubeconfig.yaml
kubectl get nodes
```

No `cloudflared`, no VPN, no proxy — it works from anywhere.

## Cloudflare Tunnel (cloudflared)

All external traffic goes through a Cloudflare Tunnel. The tunnel runs as a Deployment inside the cluster and routes traffic based on hostname.

### Architecture

```
Internet -> Cloudflare Edge -> cloudflared pod -> internal services
                                 |
                                 +-- k8s.justmael.me     -> K8s API (192.168.1.32:6443)
                                 +-- *.justmael.me        -> Traefik (HTTP ingress)
```

### Adding a new route

1. **Add the ingress rule** in `k8s/cloudflared/configmap.yaml`:

```yaml
ingress:
  - hostname: myapp.justmael.me
    service: http://my-service.my-namespace.svc.cluster.local:8080
  # keep the catch-all last
  - service: http_status:404
```

2. **Register the DNS** in Cloudflare (one-time per hostname):

```bash
cloudflared tunnel route dns 821573bf-098d-49d9-a3d3-0b80a741b137 myapp.justmael.me
```

3. **Apply and restart**:

```bash
kubectl apply -f k8s/cloudflared/configmap.yaml
kubectl rollout restart deployment/cloudflared -n cloudflared
```

### Deploying cloudflared from scratch

```bash
# Create the namespace
kubectl apply -f k8s/cloudflared/namespace.yaml

# Create the tunnel secret (see secret.yaml.example for instructions)
kubectl apply -f k8s/cloudflared/secret.yaml

# Deploy config and pod
kubectl apply -f k8s/cloudflared/configmap.yaml
kubectl apply -f k8s/cloudflared/deployment.yaml
```

## Services

| Directory | Description |
|---|---|
| `cloudflared/` | Cloudflare Tunnel — exposes cluster services to the internet |
| `traefik/` | Ingress controller (Helm) — routes HTTP traffic inside the cluster |
| `home-assistant/` | Home automation (Helm) |
| `nginx-test/` | Test deployment to validate ingress |
| `local-path-provisioner/` | Local storage provisioner for PersistentVolumes |
