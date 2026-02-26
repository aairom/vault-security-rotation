#!/bin/bash
# Script to test the application locally without Kubernetes

set -e

echo "🧪 Testing Vault Secret Rotation Demo Locally"
echo "=============================================="
echo ""

# Detect container runtime (Docker or Podman)
CONTAINER_RUNTIME=""

if command -v podman &> /dev/null; then
    echo "✅ Using Podman"
    CONTAINER_RUNTIME="podman"
elif command -v docker &> /dev/null; then
    echo "✅ Using Docker"
    CONTAINER_RUNTIME="docker"
else
    echo "❌ Error: Neither Docker nor Podman is installed"
    echo "Please install Docker: https://docs.docker.com/get-docker/"
    echo "Or Podman: https://podman.io/getting-started/installation"
    exit 1
fi

# Check if docker-compose or podman-compose is installed
if command -v docker-compose &> /dev/null || command -v podman-compose &> /dev/null; then
    echo "✅ Compose tool available"
else
    echo "⚠️  Warning: docker-compose/podman-compose is not installed"
    echo "Installing compose is recommended for easier local testing"
fi

echo "🐳 Starting Vault in development mode..."
$CONTAINER_RUNTIME run -d \
    --name vault-dev \
    --cap-add=IPC_LOCK \
    -p 8200:8200 \
    -e VAULT_DEV_ROOT_TOKEN_ID=root \
    -e VAULT_DEV_LISTEN_ADDRESS=0.0.0.0:8200 \
    hashicorp/vault:1.15 || echo "Vault container already running"

echo ""
echo "⏳ Waiting for Vault to be ready..."
sleep 5

# Initialize Vault
echo "🔧 Initializing Vault..."
export VAULT_ADDR='http://localhost:8200'
export VAULT_TOKEN='root'

# Check if vault CLI is available
if command -v vault &> /dev/null; then
    vault secrets enable -path=secret kv-v2 2>/dev/null || echo "KV v2 already enabled"
    vault kv put secret/app/database \
        username="app_user_local" \
        password="local_password_123" \
        host="localhost" \
        port="5432" \
        database="appdb"
    echo "✅ Vault initialized with test credentials"
else
    echo "⚠️  Vault CLI not found. Using container exec..."
    $CONTAINER_RUNTIME exec vault-dev vault secrets enable -path=secret kv-v2 2>/dev/null || echo "KV v2 already enabled"
    $CONTAINER_RUNTIME exec vault-dev vault kv put secret/app/database \
        username="app_user_local" \
        password="local_password_123" \
        host="localhost" \
        port="5432" \
        database="appdb"
    echo "✅ Vault initialized with test credentials"
fi

echo ""
echo "🏗️  Building application container image..."
$CONTAINER_RUNTIME build -t vault-rotation-app:latest .

echo ""
echo "🚀 Starting application..."
if [ "$CONTAINER_RUNTIME" = "podman" ]; then
    # Podman uses host.containers.internal instead of host.docker.internal
    $CONTAINER_RUNTIME run -d \
        --name vault-rotation-app \
        -p 5000:5000 \
        -e VAULT_ADDR=http://host.containers.internal:8200 \
        -e VAULT_TOKEN=root \
        vault-rotation-app:latest || echo "Application container already running"
else
    $CONTAINER_RUNTIME run -d \
        --name vault-rotation-app \
        -p 5000:5000 \
        -e VAULT_ADDR=http://host.docker.internal:8200 \
        -e VAULT_TOKEN=root \
        --add-host=host.docker.internal:host-gateway \
        vault-rotation-app:latest || echo "Application container already running"
fi

echo ""
echo "⏳ Waiting for application to be ready..."
sleep 10

echo ""
echo "✅ Local test environment is ready!"
echo ""
echo "=================================================="
echo "📋 Access Information:"
echo "=================================================="
echo ""
echo "🌐 Application: http://localhost:5000"
echo "🔐 Vault UI: http://localhost:8200/ui"
echo "   Token: root"
echo ""
echo "=================================================="
echo "📝 Useful Commands:"
echo "=================================================="
echo ""
echo "# View application logs:"
echo "$CONTAINER_RUNTIME logs -f vault-rotation-app"
echo ""
echo "# View Vault logs:"
echo "$CONTAINER_RUNTIME logs -f vault-dev"
echo ""
echo "# Stop containers:"
echo "$CONTAINER_RUNTIME stop vault-rotation-app vault-dev"
echo ""
echo "# Remove containers:"
echo "$CONTAINER_RUNTIME rm vault-rotation-app vault-dev"
echo ""
echo "# Or use the cleanup script:"
echo "./scripts/cleanup-local.sh"
echo ""
echo "=================================================="
echo "🎉 Setup complete! Open http://localhost:5000 in your browser."
echo "=================================================="

# Made with Bob
