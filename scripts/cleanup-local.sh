#!/bin/bash
# Cleanup script for local Docker/Podman testing

set -e

echo "🧹 Cleaning up local test environment..."
echo ""

# Detect container runtime
CONTAINER_RUNTIME=""
if command -v podman &> /dev/null; then
    CONTAINER_RUNTIME="podman"
elif command -v docker &> /dev/null; then
    CONTAINER_RUNTIME="docker"
else
    echo "❌ Error: Neither Docker nor Podman is installed"
    exit 1
fi

echo "🛑 Stopping containers..."
$CONTAINER_RUNTIME stop vault-rotation-app 2>/dev/null || echo "Application container not running"
$CONTAINER_RUNTIME stop vault-dev 2>/dev/null || echo "Vault container not running"

echo ""
echo "🗑️  Removing containers..."
$CONTAINER_RUNTIME rm vault-rotation-app 2>/dev/null || echo "Application container already removed"
$CONTAINER_RUNTIME rm vault-dev 2>/dev/null || echo "Vault container already removed"

echo ""
echo "✅ Cleanup complete!"
echo ""
echo "💡 To remove the container image as well, run:"
echo "   $CONTAINER_RUNTIME rmi vault-rotation-app:latest"

# Made with Bob
