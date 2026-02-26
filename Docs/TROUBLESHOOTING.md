# 🔧 Troubleshooting Guide

This guide provides detailed solutions for common issues encountered when deploying and running the Vault Secret Rotation Demo Application.

## Table of Contents

- [Deployment Issues](#deployment-issues)
- [Runtime Issues](#runtime-issues)
- [Network Issues](#network-issues)
- [Image Issues](#image-issues)
- [Vault Issues](#vault-issues)
- [Diagnostic Commands](#diagnostic-commands)

## Deployment Issues

### Issue 1: Vault Pod CrashLoopBackOff

**Symptoms:**
```bash
$ kubectl get pods -n vault-demo
NAME                     READY   STATUS             RESTARTS   AGE
vault-664597dbf4-9gqp2   0/1     CrashLoopBackOff   5          3m55s
```

**Root Cause:**
Port conflict - Vault is configured to run in dev mode (`-dev` flag) but also has a config file mounted that tries to bind to the same port (8200).

**Error in Logs:**
```bash
$ kubectl logs vault-664597dbf4-9gqp2 -n vault-demo
Error parsing listener configuration.
Error initializing listener of type tcp: listen tcp4 0.0.0.0:8200: bind: address already in use
```

**Solution:**
The issue has been fixed in `k8s/vault-deployment.yaml` by removing the ConfigMap and config volume mount. If you still encounter this:

```bash
# Delete and redeploy Vault
kubectl delete -f k8s/vault-deployment.yaml
kubectl apply -f k8s/vault-deployment.yaml

# Wait for Vault to be ready
kubectl wait --for=condition=ready pod -l app=vault -n vault-demo --timeout=120s
```

**Prevention:**
When running Vault in dev mode, don't mount external configuration files. Dev mode has its own built-in configuration.

---

### Issue 2: Application Pod ImagePullBackOff

**Symptoms:**
```bash
$ kubectl get pods -n vault-demo
NAME                                  READY   STATUS             RESTARTS   AGE
vault-rotation-app-5c86897678-7jmt5   0/1     ImagePullBackOff   0          1m
```

**Root Cause:**
The Docker image `vault-rotation-app:latest` doesn't exist in Minikube's container registry.

**Error in Events:**
```bash
$ kubectl describe pod vault-rotation-app-5c86897678-7jmt5 -n vault-demo
Events:
  Warning  Failed     1s    kubelet  Failed to pull image "vault-rotation-app:latest": rpc error: code = Unknown desc = Error response from daemon: pull access denied for vault-rotation-app
```

**Solution:**

**For Podman Users (Recommended):**
```bash
# Build the image
podman build -t vault-rotation-app:latest .

# Save and load into Minikube
podman save vault-rotation-app:latest -o /tmp/vault-rotation-app.tar
minikube image load /tmp/vault-rotation-app.tar
rm /tmp/vault-rotation-app.tar

# Verify image is loaded
minikube image ls | grep vault-rotation

# Update deployment if needed (image should be localhost/vault-rotation-app:latest)
kubectl apply -f k8s/app-deployment.yaml

# Delete pod to force recreation
kubectl delete pod -l app=vault-rotation-app -n vault-demo
```

**For Docker Users:**
```bash
# Set Docker environment to use Minikube's daemon
eval $(minikube docker-env)

# Build the image
docker build -t vault-rotation-app:latest .

# Verify
docker images | grep vault-rotation

# Delete pod to force recreation
kubectl delete pod -l app=vault-rotation-app -n vault-demo
```

**Prevention:**
Always build images in Minikube's container environment before deploying.

---

### Issue 3: Application Pod Permission Denied

**Symptoms:**
```bash
$ kubectl logs vault-rotation-app-84cd77dc56-hhgn8 -n vault-demo
/usr/local/bin/python3.11: can't open file '/root/.local/bin/gunicorn': [Errno 13] Permission denied
```

**Root Cause:**
The Dockerfile switches to a non-root user (`appuser`), but Python packages were installed in `/root/.local`, which the non-root user cannot access.

**Solution:**
The Dockerfile has been fixed to copy packages to `/home/appuser/.local`. Rebuild the image:

```bash
# Rebuild with fixed Dockerfile
podman build -t vault-rotation-app:latest .

# Save and load into Minikube
podman save vault-rotation-app:latest -o /tmp/vault-rotation-app.tar
minikube image load /tmp/vault-rotation-app.tar
rm /tmp/vault-rotation-app.tar

# Delete pod to force recreation with new image
kubectl delete pod -l app=vault-rotation-app -n vault-demo
```

**Prevention:**
When using non-root users in containers, ensure all files and directories are owned by that user.

---

### Issue 4: Application Pod Not Ready (Readiness Probe Failing)

**Symptoms:**
```bash
$ kubectl get pods -n vault-demo
NAME                                  READY   STATUS    RESTARTS   AGE
vault-rotation-app-84cd77dc56-vdbbp   0/1     Running   0          2m

$ kubectl describe pod vault-rotation-app-84cd77dc56-vdbbp -n vault-demo
Events:
  Warning  Unhealthy  1s (x10 over 46s)  kubelet  Readiness probe failed: HTTP probe failed with statuscode: 503
```

**Root Cause:**
The application's initialization code was inside the `if __name__ == '__main__':` block, which doesn't execute when gunicorn loads the module. The `/ready` endpoint returns 503 until credentials are initialized.

**Error in Logs:**
```bash
$ kubectl logs vault-rotation-app-84cd77dc56-vdbbp -n vault-demo
[2026-02-26 10:25:08 +0000] [1] [INFO] Starting gunicorn 21.2.0
[2026-02-26 10:25:08 +0000] [1] [INFO] Listening at: http://0.0.0.0:5000 (1)
# No initialization logs!
```

**Solution:**
The `app.py` has been fixed to initialize outside the `if __name__ == '__main__':` block. Rebuild:

```bash
# Rebuild with fixed app.py
podman build -t vault-rotation-app:latest .

# Save and load into Minikube
podman save vault-rotation-app:latest -o /tmp/vault-rotation-app.tar
minikube image load /tmp/vault-rotation-app.tar
rm /tmp/vault-rotation-app.tar

# Delete pod to force recreation
kubectl delete pod -l app=vault-rotation-app -n vault-demo

# Wait for pod to be ready
kubectl wait --for=condition=ready pod -l app=vault-rotation-app -n vault-demo --timeout=120s
```

**Verification:**
```bash
# Check logs for initialization messages
kubectl logs -l app=vault-rotation-app -n vault-demo | grep "Application initialized"
# Should see: "Application initialized successfully"
```

**Prevention:**
When using WSGI servers like gunicorn, place initialization code at module level, not inside `if __name__ == '__main__':`.

---

## Runtime Issues

### Issue 5: Application URL Not Accessible

**Symptoms:**
```bash
$ curl http://$(minikube ip):30500
curl: (7) Failed to connect to 192.168.49.2 port 30500: Connection refused
```

**Possible Causes:**
1. Pod is not ready
2. Service is not properly configured
3. Network routing issues
4. Firewall blocking the port

**Solutions:**

**Solution A: Use Port Forwarding (Recommended)**
```bash
# Port forward the service
kubectl port-forward -n vault-demo svc/vault-rotation-app 5000:5000

# Access locally
curl http://localhost:5000/api/status
# Or open in browser: http://localhost:5000
```

**Solution B: Verify Pod and Service Status**
```bash
# Check pod is ready
kubectl get pods -n vault-demo
# Should show: vault-rotation-app-xxx   1/1     Running

# Check service
kubectl get svc -n vault-demo vault-rotation-app
# Should show: NodePort with 30500:5000

# Test from within cluster
kubectl exec -n vault-demo deployment/vault-rotation-app -- curl -s http://localhost:5000/api/status
```

**Solution C: Use Minikube Service Command**
```bash
# Get the URL
minikube service vault-rotation-app -n vault-demo --url

# Or open in browser automatically
minikube service vault-rotation-app -n vault-demo
```

**Solution D: Enable Minikube Tunnel (macOS/Windows)**
```bash
# In a separate terminal, run:
minikube tunnel

# Then access the NodePort
curl http://$(minikube ip):30500
```

---

### Issue 6: Vault Connection Errors

**Symptoms:**
```bash
$ kubectl logs -l app=vault-rotation-app -n vault-demo
2026-02-26 10:25:45,951 - app - ERROR - Failed to initialize Vault client
```

**Root Cause:**
Application cannot connect to Vault service.

**Diagnostic Steps:**
```bash
# 1. Check Vault pod is running
kubectl get pods -n vault-demo -l app=vault

# 2. Check Vault service
kubectl get svc -n vault-demo vault

# 3. Test connectivity from app pod
kubectl exec -n vault-demo deployment/vault-rotation-app -- curl -s http://vault:8200/v1/sys/health

# 4. Check Vault logs
kubectl logs -l app=vault -n vault-demo
```

**Solutions:**

**If Vault pod is not running:**
```bash
kubectl describe pod -l app=vault -n vault-demo
# Check events for errors
```

**If service doesn't exist:**
```bash
kubectl apply -f k8s/vault-deployment.yaml
```

**If connectivity fails:**
```bash
# Check DNS resolution
kubectl exec -n vault-demo deployment/vault-rotation-app -- nslookup vault

# Verify service endpoints
kubectl get endpoints -n vault-demo vault
```

---

## Network Issues

### Issue 7: Minikube Driver Mismatch

**Symptoms:**
```bash
$ minikube start --driver=podman
Error: The existing "minikube" cluster was created using the "docker" driver, which is incompatible with requested "podman" driver.
```

**Solutions:**

**Option 1: Use Setup Script (Recommended)**
```bash
./scripts/setup-minikube.sh
# The script will detect the mismatch and prompt you with options
```

**Option 2: Delete and Recreate**
```bash
# Delete existing cluster
minikube delete

# Start with desired driver
minikube start --driver=podman --cpus=2 --memory=4096

# Redeploy
./scripts/setup-minikube.sh
```

**Option 3: Use Existing Driver**
```bash
# Start with existing driver
minikube start

# Continue with deployment
./scripts/setup-minikube.sh
```

---

### Issue 8: Port Conflicts

**Symptoms:**
```bash
Error: listen tcp :5000: bind: address already in use
```

**Solution:**
```bash
# Find what's using the port
lsof -i :5000
lsof -i :8200

# Kill the process
kill -9 <PID>

# Or use different ports in docker-compose.yml or port-forward
kubectl port-forward -n vault-demo svc/vault-rotation-app 5001:5000
```

---

## Image Issues

### Issue 9: Image Build Failures

**Symptoms:**
```bash
$ podman build -t vault-rotation-app:latest .
Error: error building at STEP "RUN pip install...": error while running runtime
```

**Solutions:**

**Check Dockerfile syntax:**
```bash
# Validate Dockerfile
podman build --no-cache -t vault-rotation-app:latest .
```

**Check requirements.txt:**
```bash
# Test pip install locally
python3 -m venv test-env
source test-env/bin/activate
pip install -r requirements.txt
```

**Clear build cache:**
```bash
# Podman
podman system prune -a

# Docker
docker system prune -a
```

---

### Issue 10: Wrong Image Tag in Minikube

**Symptoms:**
```bash
$ minikube image ls | grep vault-rotation
localhost/vault-rotation-app:latest

# But deployment uses:
image: vault-rotation-app:latest  # Missing localhost/ prefix
```

**Solution:**
Update `k8s/app-deployment.yaml`:
```yaml
containers:
- name: app
  image: localhost/vault-rotation-app:latest  # Add localhost/ prefix
  imagePullPolicy: IfNotPresent
```

Then apply:
```bash
kubectl apply -f k8s/app-deployment.yaml
kubectl delete pod -l app=vault-rotation-app -n vault-demo
```

---

## Vault Issues

### Issue 11: Vault Initialization Fails

**Symptoms:**
```bash
$ ./vault/init-vault.sh
Error: connection refused
```

**Solutions:**

**Check Vault is accessible:**
```bash
# Port forward Vault
kubectl port-forward -n vault-demo svc/vault 8200:8200 &

# Test connection
curl http://localhost:8200/v1/sys/health
```

**Manual initialization:**
```bash
export VAULT_ADDR='http://localhost:8200'
export VAULT_TOKEN='root'

# Enable KV v2 engine
vault secrets enable -path=secret kv-v2

# Create initial secret
vault kv put secret/app/database \
  username=app_user_$(date +%Y%m%d_%H%M%S) \
  password=secure_pass_$(openssl rand -hex 8) \
  host=postgres \
  port=5432 \
  database=appdb
```

---

## Diagnostic Commands

### Quick Health Check

```bash
# Check all resources
kubectl get all -n vault-demo

# Check pod status
kubectl get pods -n vault-demo -o wide

# Check services
kubectl get svc -n vault-demo

# Check events
kubectl get events -n vault-demo --sort-by='.lastTimestamp'
```

### Detailed Pod Inspection

```bash
# Describe pod
kubectl describe pod -l app=vault-rotation-app -n vault-demo

# View logs
kubectl logs -f -l app=vault-rotation-app -n vault-demo

# View previous logs (if pod restarted)
kubectl logs -l app=vault-rotation-app -n vault-demo --previous

# Execute commands in pod
kubectl exec -it -n vault-demo deployment/vault-rotation-app -- /bin/sh
```

### Network Diagnostics

```bash
# Test DNS resolution
kubectl exec -n vault-demo deployment/vault-rotation-app -- nslookup vault

# Test connectivity
kubectl exec -n vault-demo deployment/vault-rotation-app -- curl -v http://vault:8200/v1/sys/health

# Check endpoints
kubectl get endpoints -n vault-demo

# Test from outside cluster
curl -v http://$(minikube ip):30500/health
```

### Image Diagnostics

```bash
# List images in Minikube
minikube image ls | grep vault

# Check image details
minikube ssh docker images vault-rotation-app:latest

# Verify image is loaded
kubectl describe pod -l app=vault-rotation-app -n vault-demo | grep Image
```

### Vault Diagnostics

```bash
# Check Vault status
kubectl exec -n vault-demo deployment/vault -- vault status

# List secrets
kubectl exec -n vault-demo deployment/vault -- vault kv list secret/app/

# Read secret
kubectl exec -n vault-demo deployment/vault -- vault kv get secret/app/database
```

---

## Complete Reset Procedure

If all troubleshooting fails, perform a complete reset:

```bash
# 1. Clean up Kubernetes resources
./scripts/cleanup.sh

# 2. Delete Minikube cluster
minikube delete

# 3. Remove local images (optional)
podman rmi vault-rotation-app:latest
podman system prune -a

# 4. Start fresh
./scripts/setup-minikube.sh
```

---

## Getting Help

If you're still experiencing issues:

1. **Check logs**: Always start with pod logs
2. **Review events**: Kubernetes events often contain helpful error messages
3. **Verify prerequisites**: Ensure all required tools are installed and up to date
4. **Check documentation**: Review [Architecture Documentation](ARCHITECTURE.md) and [Podman Setup Guide](PODMAN_SETUP.md)
5. **Test components individually**: Isolate the problem by testing each component separately

---

**Last Updated**: 2026-02-26