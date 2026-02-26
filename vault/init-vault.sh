#!/bin/bash
# Script to initialize Vault with secrets and policies for the demo application

set -e

echo "🔐 Initializing Vault for Secret Rotation Demo..."

# Wait for Vault to be ready
echo "⏳ Waiting for Vault to be ready..."
until curl -s http://localhost:8200/v1/sys/health | grep -q "initialized"; do
    echo "Waiting for Vault..."
    sleep 2
done

echo "✅ Vault is ready!"

# Set Vault address and token
export VAULT_ADDR='http://localhost:8200'
export VAULT_TOKEN='root'

# Enable KV v2 secrets engine
echo "📝 Enabling KV v2 secrets engine..."
vault secrets enable -path=secret kv-v2 || echo "KV v2 already enabled"

# Create initial database credentials
echo "🔑 Creating initial database credentials..."
vault kv put secret/app/database \
    username="app_user_$(date +%Y%m%d_%H%M%S)" \
    password="$(openssl rand -base64 32)" \
    host="postgres" \
    port="5432" \
    database="appdb"

# Create a policy for the application
echo "📋 Creating application policy..."
vault policy write app-policy - <<EOF
# Allow reading database credentials
path "secret/data/app/database" {
  capabilities = ["read"]
}

# Allow listing secrets
path "secret/metadata/app/*" {
  capabilities = ["list"]
}

# Allow creating/updating database credentials
path "secret/data/app/database" {
  capabilities = ["create", "update"]
}
EOF

# Enable AppRole auth method
echo "🔐 Enabling AppRole authentication..."
vault auth enable approle || echo "AppRole already enabled"

# Create a role for the application
echo "👤 Creating application role..."
vault write auth/approle/role/app-role \
    token_policies="app-policy" \
    token_ttl=1h \
    token_max_ttl=4h

# Get role ID and secret ID
echo "🎫 Generating AppRole credentials..."
ROLE_ID=$(vault read -field=role_id auth/approle/role/app-role/role-id)
SECRET_ID=$(vault write -field=secret_id -f auth/approle/role/app-role/secret-id)

echo ""
echo "✅ Vault initialization complete!"
echo ""
echo "📋 Application Credentials:"
echo "   Role ID: $ROLE_ID"
echo "   Secret ID: $SECRET_ID"
echo ""
echo "🔗 Vault UI: http://localhost:8200/ui"
echo "   Token: root"
echo ""
echo "💡 To use AppRole authentication in the app, set these environment variables:"
echo "   export VAULT_ROLE_ID='$ROLE_ID'"
echo "   export VAULT_SECRET_ID='$SECRET_ID'"
echo ""

# Optional: Enable database secrets engine for dynamic credentials
echo "🗄️  Setting up database secrets engine (optional)..."
vault secrets enable database || echo "Database secrets engine already enabled"

echo ""
echo "🎉 Setup complete! You can now deploy the application."

# Made with Bob
