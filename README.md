# Homelab Talos Kubernetes on Proxmox

Automated deployment of a [Talos Linux](https://www.talos.dev/) cluster on Proxmox via Ansible.

Architecture: 1 control plane + 2 workers (extensible).

## Prerequisites

On your local machine:
- `ansible` + collection `community.general` (`ansible-galaxy collection install community.general`)
- `talosctl` ([install](https://www.talos.dev/latest/talos-guides/install/talosctl/))
- `kubectl`
- Root SSH access to Proxmox (`ssh-copy-id root@192.168.1.29`)

## Setup

```bash
# 1. Configure Proxmox (once only, after a fresh install)
ansible-playbook playbooks/setup-proxmox.yml -e proxmox_password=<your_root_password>

# 2. Create the credentials file with the displayed token
cp credentials.yml.example credentials.yml
# Fill in credentials.yml with the values

# 3. Adjust IPs and specs in group_vars/all.yml if needed
```

## Deploy the cluster

```bash
ansible-playbook deploy-cluster.yml -e @credentials.yml
```

Creates 1 CP + 2 workers, generates Talos configs if missing, bootstraps the cluster, retrieves the kubeconfig.

```bash
export KUBECONFIG=$(pwd)/secrets/kubeconfig
kubectl get nodes
```

## Add a worker

```bash
ansible-playbook playbooks/add-worker.yml -e @credentials.yml \
  -e worker_vmid=203 \
  -e worker_name=talos-worker-3 \
  -e worker_ip=192.168.1.35
```

## Remove a worker

```bash
ansible-playbook playbooks/remove-worker.yml -e @credentials.yml \
  -e worker_vmid=203 \
  -e worker_ip=192.168.1.35
```

Drains the node, resets Talos, removes it from the cluster, destroys the VM.

## Destroy everything

```bash
ansible-playbook nuke-cluster.yml -e @credentials.yml
```

Deletes all VMs (workers + CP), the nocloud ISOs, the image cache, and the `secrets/` directory.

## Structure

```
├── deploy-cluster.yml        # Deploys the full cluster
├── nuke-cluster.yml          # Destroys the entire cluster
├── credentials.yml.example   # Proxmox secrets template
├── group_vars/all.yml        # Cluster config (IPs, VM specs, versions)
├── roles/talos_vm/           # Role: Talos VM creation/destruction
├── playbooks/
│   ├── setup-proxmox.yml     # Prepares a fresh Proxmox
│   ├── add-worker.yml        # Adds a worker
│   └── remove-worker.yml     # Removes a worker
└── secrets/                  # Generated at runtime (gitignored)
```

