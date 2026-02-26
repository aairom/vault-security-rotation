# 🔐 Vault Secret Rotation Demo Application

A comprehensive demonstration of automatic secret rotation using HashiCorp Vault, containerized with Docker and deployable on Kubernetes (Minikube).

## 📋 Overview

This application demonstrates:
- **Automatic Secret Rotation**: Database credentials rotate every 24 hours (and every 5 minutes for demo purposes)
- **HashiCorp Vault Integration**: Secure secret storage and management
- **Real-time Monitoring**: Web UI showing current credentials and rotation status
- **Kubernetes Deployment**: Production-ready deployment manifests
- **Container Security**: Multi-stage Docker builds with non-root user

## 🏗️ Architecture

For detailed architecture diagrams and explanations, see [Architecture Documentation](Docs/ARCHITECTURE.md).

```
┌─────────────────┐         ┌──────────────┐
│   Web Browser   │────────▶│  Flask App   │
└─────────────────┘         │  (Port 5000) │
                            └──────┬───────┘
                                   │
                                   │ HVAC Client
                                   │
                            ┌──────▼───────┐
                            │    Vault     │
                            │  (Port 8200) │
                            └──────────────┘
                                   │
                            ┌──────▼───────┐
                            │   Secrets    │
                            │  KV Store    │
                            └──────────────┘
```

### Components

1. **Flask Application** (`app.py`)
   - Web UI for monitoring secret rotation
   - REST API endpoints for status and manual rotation
   - Background scheduler for automatic rotation
   - Health and readiness probes for Kubernetes

2. **HashiCorp Vault**
   - KV v2 secrets engine for storing credentials
   - AppRole authentication method
   - Policy-based access control

3. **Kubernetes Resources**
   - Namespace isolation
   - Deployments for Vault and application
   - Services for network access
   - ConfigMaps for configuration
   - PersistentVolumeClaim for Vault data

## 🚀 Quick Start

### Prerequisites

- **Container Runtime**:
  - [Docker](https://docs.docker.com/get-docker/) OR
  - [Podman](https://podman.io/getting-started/installation) (fully supported)
- **Minikube**: [Install Minikube](https://minikube.sigs.k8s.io/docs/start/)
- **kubectl**: [Install kubectl](https://kubernetes.io/docs/tasks/tools/)
- **Vault CLI** (optional): [Install Vault](https://developer.hashicorp.com/vault/downloads)

> **Note**: All scripts automatically detect and support both Docker and Podman. No configuration changes needed!

### Option 1: Deploy on Minikube (Recommended)

1. **Clone the repository**
   ```bash
   cd vault-security-rotation
   ```

2. **Make scripts executable**
   ```bash
   chmod +x scripts/*.sh vault/*.sh
   ```

3. **Run the setup script**
   ```bash
   ./scripts/setup-minikube.sh
   ```

4. **Access the application**
   - The script will display the application URL (e.g., `http://192.168.49.2:30500`)
   - Open the URL in your browser

### Option 2: Test Locally with Docker

1. **Run the local test script**
   ```bash
   chmod +x scripts/*.sh
   ./scripts/test-local.sh
   ```

2. **Access the application**
   - Application: http://localhost:5000
   - Vault UI: http://localhost:8200/ui (Token: `root`)

## 📖 Detailed Setup Instructions

### Manual Minikube Deployment

If you prefer to deploy manually:

```bash
# Start Minikube (the script will auto-detect your container runtime)
minikube start --driver=podman --cpus=2 --memory=4096  # For Podman
# OR
minikube start --driver=docker --cpus=2 --memory=4096  # For Docker

# Set container environment (Podman or Docker)
eval $(minikube podman-env)  # For Podman
# OR
eval $(minikube docker-env)  # For Docker

# Build the application image
podman build -t vault-rotation-app:latest .  # For Podman
# OR
docker build -t vault-rotation-app:latest .  # For Docker

# Create namespace
kubectl apply -f k8s/namespace.yaml

# Deploy Vault
kubectl apply -f k8s/vault-deployment.yaml

# Wait for Vault to be ready
kubectl wait --for=condition=ready pod -l app=vault -n vault-demo --timeout=120s

# Initialize Vault (port-forward in another terminal)
kubectl port-forward -n vault-demo svc/vault 8200:8200 &
./vault/init-vault.sh

# Deploy the application
kubectl apply -f k8s/app-deployment.yaml

# Wait for application to be ready
kubectl wait --for=condition=ready pod -l app=vault-rotation-app -n vault-demo --timeout=120s

# Get the application URL
echo "Application URL: http://$(minikube ip):30500"
```

## 🎯 Features

### Web UI

The application provides a beautiful, real-time dashboard showing:

- **Connection Status**: Vault and database connectivity
- **Current Credentials**: Active username and rotation count
- **Rotation Schedule**: Last and next rotation times with countdown
- **Activity Log**: Real-time rotation events
- **Manual Rotation**: Button to trigger immediate rotation

### API Endpoints

- `GET /` - Web UI dashboard
- `GET /api/status` - Get current rotation status (JSON)
- `POST /api/rotate` - Manually trigger credential rotation
- `GET /health` - Health check endpoint
- `GET /ready` - Readiness check endpoint

### Secret Rotation

The application demonstrates two rotation schedules:

1. **Production Schedule**: Every 24 hours
2. **Demo Schedule**: Every 5 minutes (for demonstration)

Rotation process:
1. Request new credentials from Vault
2. Update application state
3. Log rotation event
4. Update UI in real-time

## 🔧 Configuration

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `VAULT_ADDR` | Vault server address | `http://vault:8200` |
| `VAULT_TOKEN` | Vault authentication token | `root` |
| `VAULT_NAMESPACE` | Vault namespace (Enterprise) | `""` |
| `DB_SECRET_PATH` | Path to database secrets | `database/creds/app-role` |

### Vault Configuration

The application uses:
- **KV v2 Secrets Engine**: Path `secret/`
- **Secret Path**: `secret/app/database`
- **Policy**: `app-policy` (defined in `vault/policies/app-policy.hcl`)

## 📊 Monitoring

### View Logs

```bash
# Application logs
kubectl logs -f -l app=vault-rotation-app -n vault-demo

# Vault logs
kubectl logs -f -l app=vault -n vault-demo
```

### Access Vault UI

```bash
# Get Vault service URL
minikube service vault -n vault-demo --url

# Or port-forward
kubectl port-forward -n vault-demo svc/vault 8200:8200
# Then access: http://localhost:8200/ui
# Token: root
```

### Access Application Locally

```bash
# Port-forward the application
kubectl port-forward -n vault-demo svc/vault-rotation-app 5000:5000
# Then access: http://localhost:5000
```

## 🧪 Testing

### Manual Secret Rotation

1. Open the web UI
2. Click the "Rotate Now" button
3. Observe the new credentials and updated rotation count

### Verify Vault Integration

```bash
# Access Vault pod
kubectl exec -it -n vault-demo $(kubectl get pod -n vault-demo -l app=vault -o jsonpath='{.items[0].metadata.name}') -- sh

# Inside the pod
export VAULT_ADDR='http://127.0.0.1:8200'
export VAULT_TOKEN='root'

# Read current secret
vault kv get secret/app/database

# List secrets
vault kv list secret/app/
```

## 🐳 Podman Support

This application fully supports Podman as an alternative to Docker. All scripts automatically detect whether you're using Podman or Docker and adjust accordingly.

For detailed Podman setup instructions, see [Podman Setup Guide](Docs/PODMAN_SETUP.md).

### Quick Podman Setup

```bash
# Install Podman (macOS)
brew install podman
podman machine init
podman machine start

# Use the setup script (auto-detects Podman)
./scripts/setup-minikube.sh
```

### Key Differences

- Uses `minikube podman-env` instead of `docker-env`
- Container networking uses `host.containers.internal`
- All commands use `podman` instead of `docker`
- Fully rootless by default (more secure)

## 🧹 Cleanup

### Minikube Cleanup

```bash
# Remove all resources
./scripts/cleanup.sh

# Or manually
kubectl delete namespace vault-demo

# Stop Minikube
minikube stop

# Delete Minikube cluster
minikube delete
```

### Local Docker Cleanup

```bash
# Remove containers
./scripts/cleanup-local.sh

# Or manually
docker stop vault-rotation-app vault-dev
docker rm vault-rotation-app vault-dev
docker rmi vault-rotation-app:latest
```

## 📁 Project Structure

```
vault-security-rotation/
├── app.py                      # Main Flask application
├── requirements.txt            # Python dependencies
├── Dockerfile                  # Multi-stage Docker build
├── .dockerignore              # Docker build exclusions
├── docker-compose.yml         # Docker Compose configuration
├── .gitignore                 # Git exclusions
├── README.md                  # This file
├── Docs/                      # Documentation
│   ├── ARCHITECTURE.md        # Architecture diagrams & explanations
│   └── PODMAN_SETUP.md        # Podman-specific setup guide
├── templates/
│   └── index.html             # Web UI dashboard
├── k8s/                       # Kubernetes manifests
│   ├── namespace.yaml         # Namespace definition
│   ├── vault-deployment.yaml  # Vault deployment & service
│   └── app-deployment.yaml    # Application deployment & service
├── vault/                     # Vault configuration
│   ├── init-vault.sh          # Vault initialization script
│   └── policies/
│       └── app-policy.hcl     # Application access policy
└── scripts/                   # Utility scripts
    ├── setup-minikube.sh      # Automated Minikube setup
    ├── cleanup.sh             # Minikube cleanup
    ├── test-local.sh          # Local Docker testing
    └── cleanup-local.sh       # Local cleanup
```

## 🔒 Security Considerations

### Production Recommendations

1. **Use AppRole Authentication**: Replace root token with AppRole
   ```python
   # In app.py, replace token auth with AppRole
   client = hvac.Client(url=VAULT_ADDR)
   client.auth.approle.login(
       role_id=os.getenv('VAULT_ROLE_ID'),
       secret_id=os.getenv('VAULT_SECRET_ID')
   )
   ```

2. **Enable TLS**: Configure Vault with TLS certificates
3. **Use Secrets Management**: Store Vault tokens in Kubernetes secrets
4. **Implement RBAC**: Use Kubernetes RBAC for pod security
5. **Network Policies**: Restrict network access between pods
6. **Vault Enterprise**: Consider Vault Enterprise for namespaces and replication

### Current Security Features

- ✅ Non-root container user
- ✅ Multi-stage Docker build
- ✅ Vault policy-based access control
- ✅ Health and readiness probes
- ✅ Resource limits in Kubernetes
- ✅ Namespace isolation

## 📚 Documentation

### Project Documentation

- **[Architecture Documentation](Docs/ARCHITECTURE.md)** - Detailed architecture diagrams with Mermaid charts
- **[Troubleshooting Guide](Docs/TROUBLESHOOTING.md)** - Comprehensive troubleshooting and solutions
- **[Podman Setup Guide](Docs/PODMAN_SETUP.md)** - Podman-specific configuration and setup

### External Resources

- [HashiCorp Vault Tutorials](https://developer.hashicorp.com/vault/tutorials)
- [Vault Commands](https://developer.hashicorp.com/vault/docs/commands)
- [Vault API](https://developer.hashicorp.com/vault/api-docs)
- [Vault on Kubernetes](https://developer.hashicorp.com/vault/tutorials/kubernetes)
- [Vault GitHub Repository](https://github.com/hashicorp/vault)
- [Podman Documentation](https://docs.podman.io/)
- [Minikube Documentation](https://minikube.sigs.k8s.io/docs/)

## 🤝 Contributing

Contributions are welcome! Areas for improvement:

- Add database integration (PostgreSQL, MySQL)
- Implement dynamic database credentials
- Add more authentication methods
- Enhance monitoring and metrics
- Add integration tests
- Implement CI/CD pipeline

## 📝 License

This project is provided as-is for educational and demonstration purposes.

## 🆘 Troubleshooting

For detailed troubleshooting information, see [Troubleshooting Guide](Docs/TROUBLESHOOTING.md).

### Quick Fixes

#### 1. Vault Pod CrashLoopBackOff

**Symptoms:**
```bash
kubectl get pods -n vault-demo
# NAME                     READY   STATUS             RESTARTS   AGE
# vault-xxx                0/1     CrashLoopBackOff   5          3m
```

**Cause:** Port conflict - Vault dev mode and config file both trying to bind to port 8200.

**Solution:** The deployment has been fixed to remove the config mount. If you encounter this:
```bash
# Check logs
kubectl logs -l app=vault -n vault-demo

# Look for: "bind: address already in use"

# The fix is already applied in k8s/vault-deployment.yaml
# Just redeploy:
kubectl delete -f k8s/vault-deployment.yaml
kubectl apply -f k8s/vault-deployment.yaml
```

#### 2. Application Pod ImagePullBackOff

**Symptoms:**
```bash
kubectl get pods -n vault-demo
# NAME                              READY   STATUS             RESTARTS   AGE
# vault-rotation-app-xxx            0/1     ImagePullBackOff   0          1m
```

**Cause:** Image not available in Minikube's container registry.

**Solution:**
```bash
# For Podman users (recommended):
podman build -t vault-rotation-app:latest .
podman save vault-rotation-app:latest -o /tmp/vault-rotation-app.tar
minikube image load /tmp/vault-rotation-app.tar
rm /tmp/vault-rotation-app.tar

# For Docker users:
eval $(minikube docker-env)
docker build -t vault-rotation-app:latest .

# Verify image is loaded
minikube image ls | grep vault-rotation

# Update deployment to use correct image name
# Image should be: localhost/vault-rotation-app:latest
kubectl delete pod -l app=vault-rotation-app -n vault-demo
```

#### 3. Application Pod Permission Denied

**Symptoms:**
```bash
kubectl logs vault-rotation-app-xxx -n vault-demo
# /usr/local/bin/python3.11: can't open file '/root/.local/bin/gunicorn': [Errno 13] Permission denied
```

**Cause:** Non-root user can't access packages in `/root/.local`.

**Solution:** The Dockerfile has been fixed. Rebuild the image:
```bash
podman build -t vault-rotation-app:latest .
podman save vault-rotation-app:latest -o /tmp/vault-rotation-app.tar
minikube image load /tmp/vault-rotation-app.tar
rm /tmp/vault-rotation-app.tar
kubectl delete pod -l app=vault-rotation-app -n vault-demo
```

#### 4. Application Pod Not Ready (Readiness Probe Failing)

**Symptoms:**
```bash
kubectl get pods -n vault-demo
# NAME                              READY   STATUS    RESTARTS   AGE
# vault-rotation-app-xxx            0/1     Running   0          2m

kubectl describe pod vault-rotation-app-xxx -n vault-demo
# Readiness probe failed: HTTP probe failed with statuscode: 503
```

**Cause:** Application initialization code not running with gunicorn.

**Solution:** The app.py has been fixed to initialize outside `if __name__ == '__main__'`. Rebuild:
```bash
podman build -t vault-rotation-app:latest .
podman save vault-rotation-app:latest -o /tmp/vault-rotation-app.tar
minikube image load /tmp/vault-rotation-app.tar
rm /tmp/vault-rotation-app.tar
kubectl delete pod -l app=vault-rotation-app -n vault-demo

# Wait for pod to be ready
kubectl wait --for=condition=ready pod -l app=vault-rotation-app -n vault-demo --timeout=120s
```

#### 5. Application URL Not Accessible

**Symptoms:**
```bash
curl http://$(minikube ip):30500
# Connection refused or timeout
```

**Solutions:**

**Option A: Use Port Forwarding (Recommended)**
```bash
kubectl port-forward -n vault-demo svc/vault-rotation-app 5000:5000
# Then access: http://localhost:5000
```

**Option B: Check Service and Pod Status**
```bash
# Verify pod is ready
kubectl get pods -n vault-demo
# Should show 1/1 Running

# Check service
kubectl get svc -n vault-demo
# Should show NodePort 30500

# Test from within cluster
kubectl exec -n vault-demo deployment/vault-rotation-app -- curl -s http://localhost:5000/api/status
```

**Option C: Check Minikube Tunnel (macOS/Windows)**
```bash
# Some systems need minikube tunnel
minikube tunnel
# Then access: http://$(minikube ip):30500
```

#### 6. Minikube Driver Mismatch

**Symptoms:**
```bash
minikube start --driver=podman
# Error: The existing "minikube" cluster was created using the "docker" driver
```

**Solution:**
```bash
# Option 1: Use the setup script (handles this automatically)
./scripts/setup-minikube.sh

# Option 2: Delete and recreate
minikube delete
minikube start --driver=podman --cpus=2 --memory=4096

# Option 3: Use existing driver
minikube start  # Uses existing driver
```

#### 7. Vault Connection Issues

**Symptoms:**
```bash
kubectl logs -l app=vault-rotation-app -n vault-demo
# Error: Failed to initialize Vault client
```

**Solution:**
```bash
# Check Vault is running
kubectl get pods -n vault-demo -l app=vault

# Check Vault service
kubectl get svc -n vault-demo vault

# Test Vault connectivity from app pod
kubectl exec -n vault-demo deployment/vault-rotation-app -- curl -s http://vault:8200/v1/sys/health

# Check Vault logs
kubectl logs -l app=vault -n vault-demo
```

### Quick Diagnostic Commands

```bash
# Check all resources
kubectl get all -n vault-demo

# Check pod status and events
kubectl describe pod -l app=vault-rotation-app -n vault-demo

# View application logs
kubectl logs -f -l app=vault-rotation-app -n vault-demo

# View Vault logs
kubectl logs -f -l app=vault -n vault-demo

# Check if images are loaded
minikube image ls | grep vault

# Test API endpoint
kubectl exec -n vault-demo deployment/vault-rotation-app -- curl -s http://localhost:5000/api/status | python3 -m json.tool
```

### Complete Reset

If all else fails, perform a complete reset:

```bash
# Clean up everything
./scripts/cleanup.sh
minikube delete

# Start fresh
./scripts/setup-minikube.sh
```

## 📧 Support

For issues and questions:
1. Check the troubleshooting section above
2. Review Vault documentation
3. Check application logs
4. Verify Kubernetes resources are running

---

**Built with ❤️ using HashiCorp Vault, Python Flask, and Kubernetes**