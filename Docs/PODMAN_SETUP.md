# 🐳 Podman Setup Guide for Vault Secret Rotation Demo

This guide provides specific instructions for using Podman with this application.

## Quick Start with Podman

### 1. Install Podman

**macOS:**
```bash
brew install podman
podman machine init
podman machine start
```

**Linux:**
```bash
# Fedora/RHEL/CentOS
sudo dnf install podman

# Ubuntu/Debian
sudo apt-get install podman
```

**Windows:**
- Download and install [Podman Desktop](https://podman-desktop.io/)

### 2. Verify Installation

```bash
podman --version
podman machine list  # macOS only
```

### 3. Deploy with Minikube

The setup script automatically detects Podman:

```bash
chmod +x scripts/*.sh vault/*.sh
./scripts/setup-minikube.sh
```

When prompted about the driver mismatch, choose option 1 to delete and recreate with Podman.

## Handling Existing Minikube Clusters

If you see this error:
```
Exiting due to GUEST_DRIVER_MISMATCH: The existing "minikube" cluster was created using the "vfkit" driver, which is incompatible with requested "docker" driver.
```

### Solution 1: Use the Setup Script (Recommended)

Run the setup script and it will prompt you with options:

```bash
./scripts/setup-minikube.sh
```

You'll see:
```
Options:
  1) Delete existing cluster and create new one with podman
  2) Use existing cluster with vfkit driver
  3) Exit and manually handle the cluster
```

Choose option 1 for a clean Podman setup.

### Solution 2: Manual Cleanup

```bash
# Delete existing cluster
minikube delete

# Start fresh with Podman
minikube start --driver=podman --cpus=2 --memory=4096

# Continue with deployment
eval $(minikube podman-env)
podman build -t vault-rotation-app:latest .
kubectl apply -f k8s/
```

## Podman-Specific Commands

### Building Images

```bash
# Set Minikube's Podman environment
eval $(minikube podman-env)

# Build the application image
podman build -t vault-rotation-app:latest .
```

### Running Locally

```bash
# Use the test script (auto-detects Podman)
./scripts/test-local.sh

# Or manually:
podman run -d --name vault-dev -p 8200:8200 \
  -e VAULT_DEV_ROOT_TOKEN_ID=root \
  hashicorp/vault:1.15

podman run -d --name vault-rotation-app -p 5000:5000 \
  -e VAULT_ADDR=http://host.containers.internal:8200 \
  -e VAULT_TOKEN=root \
  vault-rotation-app:latest
```

### Managing Containers

```bash
# List running containers
podman ps

# View logs
podman logs -f vault-rotation-app
podman logs -f vault-dev

# Stop containers
podman stop vault-rotation-app vault-dev

# Remove containers
podman rm vault-rotation-app vault-dev

# Remove images
podman rmi vault-rotation-app:latest
```

## Podman Compose

If you have `podman-compose` installed:

```bash
# Install podman-compose
pip3 install podman-compose

# Start services
podman-compose up -d

# View logs
podman-compose logs -f

# Stop services
podman-compose down
```

## Differences from Docker

### Networking

- **Docker**: Uses `host.docker.internal`
- **Podman**: Uses `host.containers.internal`

The scripts automatically handle this difference.

### Rootless Mode

Podman runs rootless by default, which is more secure:

```bash
# Check if running rootless
podman info | grep rootless

# Run as root (not recommended)
sudo podman run ...
```

### Socket Location

- **Docker**: `/var/run/docker.sock`
- **Podman**: `$XDG_RUNTIME_DIR/podman/podman.sock`

### Minikube Integration

```bash
# Docker
eval $(minikube docker-env)

# Podman
eval $(minikube podman-env)
```

## Troubleshooting

### Issue: Podman machine not running (macOS)

```bash
podman machine list
podman machine start
```

### Issue: Permission denied

```bash
# Podman runs rootless by default
# If you need root access:
sudo podman ...

# Or fix permissions:
sudo chmod 666 /var/run/docker.sock  # If using Docker compatibility
```

### Issue: Cannot connect to Podman socket

```bash
# macOS - restart Podman machine
podman machine stop
podman machine start

# Linux - check Podman service
systemctl --user status podman.socket
systemctl --user start podman.socket
```

### Issue: Image not found in Minikube

```bash
# Ensure you're using Minikube's Podman environment
eval $(minikube podman-env)

# Verify environment
echo $CONTAINER_HOST

# Rebuild image
podman build -t vault-rotation-app:latest .

# List images in Minikube
podman images
```

### Issue: Port already in use

```bash
# Find what's using the port
lsof -i :5000
lsof -i :8200

# Stop conflicting containers
podman stop $(podman ps -q)
```

## Podman Desktop

If you're using Podman Desktop:

1. **Start Podman Machine**: Click "Start" in Podman Desktop
2. **Build Images**: Use the GUI or terminal
3. **View Containers**: Monitor running containers in the GUI
4. **Access Logs**: Click on containers to view logs
5. **Kubernetes**: Enable Kubernetes in settings for local testing

## Performance Tips

### macOS Specific

```bash
# Increase Podman machine resources
podman machine stop
podman machine rm
podman machine init --cpus 4 --memory 8192 --disk-size 50
podman machine start
```

### Linux Specific

```bash
# Use overlay2 storage driver for better performance
# Edit /etc/containers/storage.conf
[storage]
driver = "overlay2"
```

## Migration from Docker

If you're migrating from Docker:

```bash
# Import Docker images to Podman
docker save image:tag | podman load

# Or rebuild with Podman
podman build -t vault-rotation-app:latest .

# Docker Compose files work with podman-compose
podman-compose -f docker-compose.yml up
```

## Additional Resources

- [Podman Documentation](https://docs.podman.io/)
- [Podman Desktop](https://podman-desktop.io/)
- [Minikube with Podman](https://minikube.sigs.k8s.io/docs/drivers/podman/)
- [Podman vs Docker](https://docs.podman.io/en/latest/Introduction.html)

## Support

All scripts in this project automatically detect and support Podman. If you encounter issues:

1. Check this guide for Podman-specific solutions
2. Verify Podman is running: `podman info`
3. Check Minikube status: `minikube status`
4. Review the main README.md troubleshooting section

---

**Note**: This application is fully tested with both Docker and Podman. Choose the container runtime that best fits your needs!