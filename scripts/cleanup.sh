#!/bin/bash
# Cleanup script to remove all resources from Minikube

set -e

echo "🧹 Cleaning up Vault Secret Rotation Demo..."
echo ""


# Delete the namespace (this will delete all resources in it)
echo "🗑️  Deleting namespace and all resources..."
kubectl delete namespace vault-demo --ignore-not-found=true

echo ""
echo "⏳ Waiting for namespace to be fully deleted..."
kubectl wait --for=delete namespace/vault-demo --timeout=60s 2>/dev/null || true

echo ""
echo "✅ Cleanup complete!"
echo ""
echo "💡 To stop Minikube completely, run:"
echo "   minikube stop"
echo ""
echo "💡 To delete the Minikube cluster, run:"
echo "   minikube delete"

# Made with Bob
