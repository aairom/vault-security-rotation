#!/bin/bash
# Setup script for deploying the Vault Secret Rotation Demo on Minikube

set -e

echo "🚀 Setting up Vault Secret Rotation Demo on Minikube"
echo "=================================================="
echo ""

# Check if minikube is installed
if ! command -v minikube &> /dev/null; then
    echo "❌ Error: minikube is not installed"
    echo "Please install minikube: https://minikube.sigs.k8s.io/docs/start/"
    exit 1
fi

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo "❌ Error: kubectl is not installed"
    echo "Please install kubectl: https://kubernetes.io/docs/tasks/tools/"
    exit 1
fi

# Detect container runtime (Docker or Podman)
CONTAINER_RUNTIME=""
MINIKUBE_DRIVER=""

if command -v podman &> /dev/null; then
    echo "✅ Podman detected"
    CONTAINER_RUNTIME="podman"
    MINIKUBE_DRIVER="podman"
elif command -v docker &> /dev/null; then
    echo "✅ Docker detected"
    CONTAINER_RUNTIME="docker"
    MINIKUBE_DRIVER="docker"
else
    echo "❌ Error: Neither Docker nor Podman is installed"
    echo "Please install Docker: https://docs.docker.com/get-docker/"
    echo "Or Podman: https://podman.io/getting-started/installation"
    exit 1
fi

echo ""

# Check Minikube status and handle existing clusters
echo "🔧 Checking Minikube status..."
if minikube status &> /dev/null; then
    CURRENT_DRIVER=$(minikube profile list -o json 2>/dev/null | grep -o '"Driver":"[^"]*"' | cut -d'"' -f4 || echo "unknown")
    
    if [ "$CURRENT_DRIVER" != "$MINIKUBE_DRIVER" ] && [ "$CURRENT_DRIVER" != "unknown" ]; then
        echo "⚠️  Existing Minikube cluster uses '$CURRENT_DRIVER' driver"
        echo "   Requested driver: '$MINIKUBE_DRIVER'"
        echo ""
        echo "Options:"
        echo "  1) Delete existing cluster and create new one with $MINIKUBE_DRIVER"
        echo "  2) Use existing cluster with $CURRENT_DRIVER driver"
        echo "  3) Exit and manually handle the cluster"
        echo ""
        read -p "Enter your choice (1/2/3): " choice
        
        case $choice in
            1)
                echo "🗑️  Deleting existing Minikube cluster..."
                minikube delete
                echo "🚀 Starting new Minikube cluster with $MINIKUBE_DRIVER driver..."
                minikube start --driver=$MINIKUBE_DRIVER --cpus=2 --memory=4096
                ;;
            2)
                echo "✅ Using existing Minikube cluster with $CURRENT_DRIVER driver"
                MINIKUBE_DRIVER=$CURRENT_DRIVER
                ;;
            3)
                echo "👋 Exiting. Please handle the cluster manually:"
                echo "   To delete: minikube delete"
                echo "   To start with current driver: minikube start --driver=$CURRENT_DRIVER"
                exit 0
                ;;
            *)
                echo "❌ Invalid choice. Exiting."
                exit 1
                ;;
        esac
    else
        echo "✅ Minikube is already running with compatible driver"
    fi
else
    echo "🚀 Starting Minikube with $MINIKUBE_DRIVER driver..."
    minikube start --driver=$MINIKUBE_DRIVER --cpus=2 --memory=4096
fi

echo ""
echo "🐳 Setting container environment to use Minikube's daemon..."
if [ "$CONTAINER_RUNTIME" = "podman" ]; then
    eval $(minikube podman-env)
else
    eval $(minikube docker-env)
fi

echo ""
echo "🏗️  Building container image..."
if [ "$CONTAINER_RUNTIME" = "podman" ]; then
    podman build -t vault-rotation-app:latest .
    
    echo ""
    echo "📦 Loading image into Minikube..."
    podman save vault-rotation-app:latest -o /tmp/vault-rotation-app.tar
    minikube image load /tmp/vault-rotation-app.tar
    rm /tmp/vault-rotation-app.tar
    echo "✅ Image loaded into Minikube"
else
    docker build -t vault-rotation-app:latest .
fi

echo ""
echo "📦 Creating Kubernetes namespace..."
kubectl apply -f k8s/namespace.yaml

echo ""
echo "🔐 Deploying Vault..."
kubectl apply -f k8s/vault-deployment.yaml

echo ""
echo "⏳ Waiting for Vault to be ready..."
kubectl wait --for=condition=ready pod -l app=vault -n vault-demo --timeout=120s

echo ""
echo "🔧 Initializing Vault with secrets..."
# Port forward Vault temporarily for initialization
kubectl port-forward -n vault-demo svc/vault 8200:8200 &
PF_PID=$!
sleep 5

# Run the Vault initialization script
chmod +x vault/init-vault.sh
./vault/init-vault.sh

# Stop port forwarding
kill $PF_PID 2>/dev/null || true

echo ""
echo "🚀 Deploying the application..."
kubectl apply -f k8s/app-deployment.yaml

echo ""
echo "⏳ Waiting for application to be ready..."
kubectl wait --for=condition=ready pod -l app=vault-rotation-app -n vault-demo --timeout=120s

echo ""
echo "✅ Deployment complete!"
echo ""
echo "=================================================="
echo "📋 Access Information:"
echo "=================================================="
echo ""

# Get the Minikube IP
MINIKUBE_IP=$(minikube ip)
echo "🌐 Application URL: http://$MINIKUBE_IP:30500"
echo ""
echo "🔐 Vault UI: http://$MINIKUBE_IP:$(kubectl get svc vault -n vault-demo -o jsonpath='{.spec.ports[0].nodePort}')"
echo "   Token: root"
echo ""
echo "=================================================="
echo "📝 Useful Commands:"
echo "=================================================="
echo ""
echo "# View application logs:"
echo "kubectl logs -f -l app=vault-rotation-app -n vault-demo"
echo ""
echo "# View Vault logs:"
echo "kubectl logs -f -l app=vault -n vault-demo"
echo ""
echo "# Access Vault CLI:"
echo "kubectl exec -it -n vault-demo \$(kubectl get pod -n vault-demo -l app=vault -o jsonpath='{.items[0].metadata.name}') -- sh"
echo ""
echo "# Port forward to access locally:"
echo "kubectl port-forward -n vault-demo svc/vault-rotation-app 5000:5000"
echo "# Then access: http://localhost:5000"
echo ""
echo "# Delete everything:"
echo "kubectl delete namespace vault-demo"
echo ""
echo "=================================================="
echo "🎉 Setup complete! Open the application URL in your browser."
echo "=================================================="

# Made with Bob
