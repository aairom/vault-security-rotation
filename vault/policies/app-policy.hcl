# Policy for the vault-rotation-app application
# This policy grants the necessary permissions for the app to read and rotate secrets

# Allow reading database credentials
path "secret/data/app/database" {
  capabilities = ["read"]
}

# Allow listing secrets under app path
path "secret/metadata/app/*" {
  capabilities = ["list"]
}

# Allow creating and updating database credentials for rotation
path "secret/data/app/database" {
  capabilities = ["create", "update"]
}

# Allow reading secret metadata
path "secret/metadata/app/database" {
  capabilities = ["read"]
}

# Optional: Allow access to database secrets engine for dynamic credentials
path "database/creds/app-role" {
  capabilities = ["read"]
}

# Optional: Allow token renewal
path "auth/token/renew-self" {
  capabilities = ["update"]
}

# Optional: Allow token lookup
path "auth/token/lookup-self" {
  capabilities = ["read"]
}