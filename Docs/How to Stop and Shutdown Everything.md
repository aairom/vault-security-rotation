# How to Stop and Shutdown Everything

## Quick Shutdown

### Option 1: Use the Cleanup Script (Recommended)

```bash
./scripts/cleanup.sh
```



This will:

- Delete the `vault-demo` namespace and all resources
- Wait for everything to be cleaned up
- Keep Minikube running for future use

### Option 2: Complete Shutdown (Stop Minikube Too)

```bash
# Clean up the application
./scripts/cleanup.sh

# Stop Minikube
minikube stop
```



### Option 3: Full Reset (Delete Everything)

```bash
# Clean up the application
./scripts/cleanup.sh

# Delete the entire Minikube cluster
minikube delete
```



## Manual Shutdown Steps

If you prefer to do it manually:

### 1. Delete Kubernetes Resources

```bash
# Delete the namespace (removes all resources)
kubectl delete namespace vault-demo

# Or delete resources individually
kubectl delete -f k8s/app-deployment.yaml
kubectl delete -f k8s/vault-deployment.yaml
kubectl delete -f k8s/namespace.yaml
```



### 2. Stop Minikube

```bash
# Stop Minikube (keeps the cluster for later)
minikube stop

# Check status
minikube status
```



### 3. Delete Minikube Cluster (Optional)

```bash
# Completely remove the Minikube cluster
minikube delete

# This will delete:
# - All Kubernetes resources
# - All container images
# - All persistent volumes
# - The entire cluster
```



## Shutdown Levels

### Level 1: Stop Application Only

```bash
kubectl delete namespace vault-demo
```



- ✅ Removes application and Vault
- ✅ Minikube keeps running
- ✅ Quick restart possible

### Level 2: Stop Minikube

```bash
./scripts/cleanup.sh
minikube stop
```



- ✅ Removes application and Vault
- ✅ Stops Minikube VM
- ✅ Preserves cluster configuration
- ✅ Can restart with `minikube start`

### Level 3: Complete Cleanup

```bash
./scripts/cleanup.sh
minikube delete
```



- ✅ Removes everything
- ✅ Deletes Minikube cluster
- ✅ Fresh start next time
- ⚠️ Requires full setup again

## For Local Docker/Podman Testing

If you're running locally (not on Minikube):

```bash
# Use the cleanup script
./scripts/cleanup-local.sh

# Or manually
podman stop vault-rotation-app vault-dev
podman rm vault-rotation-app vault-dev

# Remove images (optional)
podman rmi vault-rotation-app:latest
```



## Verification

After cleanup, verify everything is stopped:

```bash
# Check Kubernetes resources
kubectl get all -n vault-demo
# Should show: No resources found

# Check Minikube status
minikube status
# Should show: Stopped (if you stopped it)

# Check running containers (for local testing)
podman ps
# Should not show vault-rotation-app or vault-dev
```



## Quick Reference

| Command                         | What It Does               |
| :------------------------------ | :------------------------- |
| `./scripts/cleanup.sh`          | Remove app from Kubernetes |
| `minikube stop`                 | Stop Minikube VM           |
| `minikube delete`               | Delete entire cluster      |
| `./scripts/cleanup-local.sh`    | Stop local containers      |
| `kubectl get all -n vault-demo` | Check what's running       |

## Restart After Shutdown

To start again after shutdown:

```bash
# If you only deleted the namespace
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/vault-deployment.yaml
kubectl apply -f k8s/app-deployment.yaml

# If you stopped Minikube
minikube start
./scripts/setup-minikube.sh

# If you deleted Minikube
./scripts/setup-minikube.sh
```



**Recommended**: Use `./scripts/cleanup.sh` for normal shutdown. It's safe, fast, and keeps Minikube ready for next time.