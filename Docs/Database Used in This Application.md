# Database Used in This Application

## Answer: **PostgreSQL** (but it's simulated)

### Evidence from Code

**1. From [`requirements.txt`](vscode-webview://15vvni6cljqd5dpa61v0k0lphh1itp1ip37c21ursvgn847u5j25/index.html?id=64194d35-551e-4638-8570-f986359c21ee&parentId=1&origin=fa6ef1de-64a7-4ea0-8f4d-9f4b6caf5607&swVersion=4&extensionId=IBM.bob-code&platform=electron&vscode-resource-base-authority=vscode-resource.vscode-cdn.net&parentOrigin=vscode-file%3A%2F%2Fvscode-app&purpose=webviewView)**

```python
psycopg2-binary==2.9.9
```



- `psycopg2` is the PostgreSQL adapter for Python
- This indicates the application is designed to work with PostgreSQL

**2. From [`app.py`](vscode-webview://15vvni6cljqd5dpa61v0k0lphh1itp1ip37c21ursvgn847u5j25/index.html?id=64194d35-551e-4638-8570-f986359c21ee&parentId=1&origin=fa6ef1de-64a7-4ea0-8f4d-9f4b6caf5607&swVersion=4&extensionId=IBM.bob-code&platform=electron&vscode-resource-base-authority=vscode-resource.vscode-cdn.net&parentOrigin=vscode-file%3A%2F%2Fvscode-app&purpose=webviewView)**

```python
import psycopg2
from psycopg2 import OperationalError
```



- The application imports the PostgreSQL library

**3. From [`app.py`](vscode-webview://15vvni6cljqd5dpa61v0k0lphh1itp1ip37c21ursvgn847u5j25/index.html?id=64194d35-551e-4638-8570-f986359c21ee&parentId=1&origin=fa6ef1de-64a7-4ea0-8f4d-9f4b6caf5607&swVersion=4&extensionId=IBM.bob-code&platform=electron&vscode-resource-base-authority=vscode-resource.vscode-cdn.net&parentOrigin=vscode-file%3A%2F%2Fvscode-app&purpose=webviewView)** - Secret initialization:

```python
'host': 'postgres',
'port': '5432',
'database': 'appdb'
```



- Port 5432 is the default PostgreSQL port
- The secret includes PostgreSQL connection details

## Important Note: **No Actual Database Running**

This is a **demonstration/simulation** application. The database functionality is **mocked**:

### From [`app.py`](vscode-webview://15vvni6cljqd5dpa61v0k0lphh1itp1ip37c21ursvgn847u5j25/index.html?id=64194d35-551e-4638-8570-f986359c21ee&parentId=1&origin=fa6ef1de-64a7-4ea0-8f4d-9f4b6caf5607&swVersion=4&extensionId=IBM.bob-code&platform=electron&vscode-resource-base-authority=vscode-resource.vscode-cdn.net&parentOrigin=vscode-file%3A%2F%2Fvscode-app&purpose=webviewView)** - Test function:

```python
def test_database_connection():
    """
    Test database connection with current credentials.
    This is a simulation - adjust for your actual database.
    """
    try:
        # This is a mock test - in production, use actual DB connection
        if current_credentials['username'] and current_credentials['password']:
            logger.info("Database connection test: SUCCESS (simulated)")
            return True
```



**Key observation**: The comment says "This is a mock test" and it only checks if credentials exist, it doesn't actually connect to PostgreSQL.

## What This Application Actually Does

### Current Behavior (Simulation)

1. ✅ Stores database credentials in Vault (KV v2 secrets engine)
2. ✅ Rotates credentials on a schedule (every 5 minutes for demo, every 24 hours in production)
3. ✅ Retrieves credentials from Vault
4. ❌ **Does NOT** actually connect to a PostgreSQL database
5. ❌ **Does NOT** deploy a PostgreSQL instance

### What It Demonstrates

- **Secret rotation workflow** with HashiCorp Vault
- **Credential management** patterns
- **Scheduled rotation** using APScheduler
- **Health checks** and readiness probes
- **API endpoints** for manual rotation

## To Add a Real PostgreSQL Database

If you wanted to add an actual PostgreSQL database, you would need to:

### 1. Add PostgreSQL Deployment

Create `k8s/postgres-deployment.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: postgres
  namespace: vault-demo
spec:
  replicas: 1
  selector:
    matchLabels:
      app: postgres
  template:
    metadata:
      labels:
        app: postgres
    spec:
      containers:
      - name: postgres
        image: postgres:15
        env:
        - name: POSTGRES_DB
          value: appdb
        - name: POSTGRES_USER
          value: postgres
        - name: POSTGRES_PASSWORD
          value: postgres
        ports:
        - containerPort: 5432
---
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: vault-demo
spec:
  selector:
    app: postgres
  ports:
  - port: 5432
    targetPort: 5432
```



### 2. Update `app.py` to Actually Connect

Replace the mock function with real connection:

```python
def test_database_connection():
    """Test database connection with current credentials."""
    try:
        conn = psycopg2.connect(
            host='postgres',
            port=5432,
            database='appdb',
            user=current_credentials['username'],
            password=current_credentials['password']
        )
        conn.close()
        logger.info("Database connection test: SUCCESS")
        return True
    except OperationalError as e:
        logger.error(f"Database connection test failed: {e}")
        return False
```



### 3. Configure Vault Database Secrets Engine

Instead of KV v2, use Vault's database secrets engine for dynamic credentials:

```bash
vault secrets enable database
vault write database/config/postgresql \
    plugin_name=postgresql-database-plugin \
    allowed_roles="app-role" \
    connection_url="postgresql://{{username}}:{{password}}@postgres:5432/appdb" \
    username="postgres" \
    password="postgres"
```



## Summary

| Aspect                | Current State   | Notes                         |
| :-------------------- | :-------------- | :---------------------------- |
| **Database Type**     | PostgreSQL      | Based on `psycopg2` library   |
| **Actually Running?** | ❌ No            | Simulated/mocked              |
| **Connection Code**   | ✅ Present       | But not used                  |
| **Purpose**           | Demo only       | Shows secret rotation pattern |
| **Credentials**       | ✅ Rotated       | Stored in Vault KV v2         |
| **To Add Real DB**    | Need deployment | See steps above               |

The application is a **proof of concept** for secret rotation workflows, not a full database application. It focuses on demonstrating how to integrate with Vault for credential management rather than actual database operations.