# 🏗️ Architecture Documentation

## System Overview

This document provides detailed architecture diagrams and explanations for the Vault Secret Rotation Demo Application.

## High-Level Architecture

```mermaid
graph TB
    subgraph "User Layer"
        Browser[Web Browser]
        API[API Client]
    end
    
    subgraph "Kubernetes Cluster"
        subgraph "vault-demo Namespace"
            subgraph "Application Pod"
                Flask[Flask App<br/>Port 5000]
                Scheduler[APScheduler<br/>Background Jobs]
                HVAC[HVAC Client<br/>Vault SDK]
            end
            
            subgraph "Vault Pod"
                VaultServer[Vault Server<br/>Port 8200]
                KVEngine[KV v2 Engine<br/>secret/]
                Storage[File Storage<br/>/vault/data]
            end
            
            AppService[Service<br/>vault-rotation-app<br/>NodePort 30500]
            VaultService[Service<br/>vault<br/>ClusterIP 8200]
            
            PVC[PersistentVolumeClaim<br/>vault-data]
        end
    end
    
    Browser -->|HTTP| AppService
    API -->|HTTP| AppService
    AppService -->|Route| Flask
    Flask -->|Vault API| HVAC
    HVAC -->|HTTP 8200| VaultService
    VaultService -->|Route| VaultServer
    VaultServer -->|Read/Write| KVEngine
    VaultServer -->|Persist| Storage
    Storage -->|Mount| PVC
    Scheduler -->|Trigger| Flask
    
    style Flask fill:#4CAF50
    style VaultServer fill:#FF9800
    style Browser fill:#2196F3
    style API fill:#2196F3
```

## Component Architecture

### Application Components

```mermaid
graph LR
    subgraph "Flask Application"
        Routes[Route Handlers<br/>/,/api/*,/health,/ready]
        State[Application State<br/>current_credentials]
        Rotation[Rotation Logic<br/>rotate_database_credentials]
        VaultClient[Vault Client<br/>initialize_vault_client]
        Scheduler[APScheduler<br/>setup_scheduler]
    end
    
    Routes -->|Read| State
    Routes -->|Trigger| Rotation
    Rotation -->|Update| State
    Rotation -->|Call| VaultClient
    VaultClient -->|Authenticate| Vault[Vault Server]
    Scheduler -->|Schedule| Rotation
    
    style Routes fill:#4CAF50
    style Rotation fill:#FF9800
    style VaultClient fill:#9C27B0
```

### Secret Rotation Flow

```mermaid
sequenceDiagram
    participant Scheduler
    participant App as Flask App
    participant Vault as Vault Server
    participant KV as KV v2 Engine
    participant UI as Web UI
    
    Note over Scheduler: Every 5 min (demo)<br/>or 24 hours (prod)
    
    Scheduler->>App: Trigger rotation
    App->>App: Log rotation start
    App->>Vault: Read secret/app/database
    Vault->>KV: Get secret
    KV-->>Vault: Return secret data
    Vault-->>App: Return credentials
    
    App->>App: Update current_credentials
    App->>App: Increment rotation_count
    App->>App: Update timestamps
    
    App->>UI: Broadcast update (SSE)
    UI->>UI: Update dashboard
    
    Note over App: Credentials rotated successfully
```

## Deployment Architecture

### Kubernetes Resources

```mermaid
graph TB
    subgraph "Kubernetes Cluster"
        NS[Namespace: vault-demo]
        
        subgraph "Vault Resources"
            VD[Deployment: vault<br/>Replicas: 1]
            VP[Pod: vault-xxx]
            VS[Service: vault<br/>ClusterIP]
            PVC[PVC: vault-data<br/>1Gi]
            VC[ConfigMap: vault-config]
        end
        
        subgraph "Application Resources"
            AD[Deployment: vault-rotation-app<br/>Replicas: 1]
            AP[Pod: vault-rotation-app-xxx]
            AS[Service: vault-rotation-app<br/>NodePort 30500]
            AC[ConfigMap: app-config]
        end
    end
    
    NS -->|Contains| VD
    NS -->|Contains| AD
    VD -->|Creates| VP
    AD -->|Creates| AP
    VP -->|Exposes| VS
    AP -->|Exposes| AS
    VP -->|Mounts| PVC
    VP -->|Uses| VC
    AP -->|Uses| AC
    AP -->|Connects to| VS
    
    style NS fill:#E3F2FD
    style VP fill:#FF9800
    style AP fill:#4CAF50
```

### Container Architecture

```mermaid
graph LR
    subgraph "Application Container"
        Base[python:3.11-slim]
        Builder[Builder Stage<br/>Install deps]
        Final[Final Stage<br/>Copy deps + app]
        User[Non-root user<br/>appuser:1000]
        Gunicorn[Gunicorn<br/>2 workers]
    end
    
    Base -->|Build| Builder
    Builder -->|Multi-stage| Final
    Final -->|Run as| User
    User -->|Starts| Gunicorn
    Gunicorn -->|Loads| App[app.py]
    
    style Base fill:#2196F3
    style Final fill:#4CAF50
    style Gunicorn fill:#FF9800
```

## Network Architecture

### Service Communication

```mermaid
graph TB
    subgraph "External Access"
        User[User Browser]
        MinikubeIP[Minikube IP<br/>192.168.49.2]
    end
    
    subgraph "Kubernetes Services"
        NodePort[NodePort Service<br/>vault-rotation-app<br/>30500:5000]
        ClusterIP[ClusterIP Service<br/>vault<br/>8200:8200]
    end
    
    subgraph "Pods"
        AppPod[App Pod<br/>Container Port 5000]
        VaultPod[Vault Pod<br/>Container Port 8200]
    end
    
    User -->|http://192.168.49.2:30500| MinikubeIP
    MinikubeIP -->|Route| NodePort
    NodePort -->|Forward| AppPod
    AppPod -->|http://vault:8200| ClusterIP
    ClusterIP -->|Forward| VaultPod
    
    style User fill:#2196F3
    style AppPod fill:#4CAF50
    style VaultPod fill:#FF9800
```

## Data Flow

### Secret Lifecycle

```mermaid
stateDiagram-v2
    [*] --> Initialization
    Initialization --> Creating: App starts
    Creating --> Stored: Write to Vault
    Stored --> Active: Credentials loaded
    Active --> Rotating: Scheduled/Manual trigger
    Rotating --> Creating: Generate new secret
    Active --> Monitoring: Health checks
    Monitoring --> Active: Status OK
    Monitoring --> Rotating: Rotation needed
    
    note right of Initialization
        Application startup
        Vault client init
    end note
    
    note right of Rotating
        Every 5 min (demo)
        Every 24 hours (prod)
    end note
```

### Request Flow

```mermaid
sequenceDiagram
    participant User
    participant NodePort
    participant AppPod
    participant Gunicorn
    participant Flask
    participant Vault
    
    User->>NodePort: GET /api/status
    NodePort->>AppPod: Forward to port 5000
    AppPod->>Gunicorn: Handle request
    Gunicorn->>Flask: Route to handler
    Flask->>Flask: Read current_credentials
    Flask->>Vault: Check authentication
    Vault-->>Flask: Auth status
    Flask-->>Gunicorn: JSON response
    Gunicorn-->>AppPod: HTTP response
    AppPod-->>NodePort: Return response
    NodePort-->>User: Display status
```

## Security Architecture

### Authentication & Authorization

```mermaid
graph TB
    subgraph "Application Security"
        NonRoot[Non-root User<br/>appuser:1000]
        Token[Vault Token<br/>root - dev only]
        Policy[Vault Policy<br/>app-policy]
    end
    
    subgraph "Vault Security"
        DevMode[Dev Mode<br/>In-memory storage]
        KVv2[KV v2 Engine<br/>Versioned secrets]
        Audit[Audit Logging]
    end
    
    subgraph "Kubernetes Security"
        Namespace[Namespace Isolation<br/>vault-demo]
        Resources[Resource Limits<br/>CPU/Memory]
        Probes[Health Probes<br/>Liveness/Readiness]
    end
    
    NonRoot -->|Uses| Token
    Token -->|Governed by| Policy
    Policy -->|Access| KVv2
    KVv2 -->|Logs to| Audit
    
    style NonRoot fill:#4CAF50
    style Token fill:#FF9800
    style Policy fill:#9C27B0
```

## Troubleshooting Architecture

### Common Issues & Solutions

```mermaid
graph TB
    Start[Issue Detected]
    
    Start --> PodCheck{Pod Status?}
    PodCheck -->|CrashLoopBackOff| VaultIssue[Vault Configuration]
    PodCheck -->|ImagePullBackOff| ImageIssue[Image Not Found]
    PodCheck -->|Running but not Ready| ProbeIssue[Readiness Probe]
    PodCheck -->|Error| AppIssue[Application Error]
    
    VaultIssue --> VaultFix[Remove config mount<br/>Use dev mode only]
    ImageIssue --> ImageFix[Build with podman<br/>Load into Minikube]
    ProbeIssue --> ProbeFix[Check /ready endpoint<br/>Verify initialization]
    AppIssue --> AppFix[Check logs<br/>Verify permissions]
    
    VaultFix --> Resolved[Issue Resolved]
    ImageFix --> Resolved
    ProbeFix --> Resolved
    AppFix --> Resolved
    
    style Start fill:#F44336
    style Resolved fill:#4CAF50
```

## Deployment Workflow

### Complete Deployment Process

```mermaid
flowchart TD
    Start([Start Deployment])
    
    Start --> CheckPrereq{Prerequisites<br/>Installed?}
    CheckPrereq -->|No| InstallTools[Install:<br/>- Minikube<br/>- kubectl<br/>- Podman/Docker]
    CheckPrereq -->|Yes| StartMinikube
    InstallTools --> StartMinikube
    
    StartMinikube[Start Minikube<br/>with Podman driver]
    StartMinikube --> SetEnv[Set Podman environment<br/>eval $(minikube podman-env)]
    
    SetEnv --> BuildImage[Build Docker image<br/>podman build -t app:latest .]
    BuildImage --> LoadImage[Load image to Minikube<br/>minikube image load]
    
    LoadImage --> CreateNS[Create namespace<br/>kubectl apply -f namespace.yaml]
    CreateNS --> DeployVault[Deploy Vault<br/>kubectl apply -f vault-deployment.yaml]
    
    DeployVault --> WaitVault{Vault Ready?}
    WaitVault -->|No| CheckVaultLogs[Check Vault logs]
    CheckVaultLogs --> FixVault[Fix configuration]
    FixVault --> DeployVault
    WaitVault -->|Yes| InitVault[Initialize Vault<br/>./vault/init-vault.sh]
    
    InitVault --> DeployApp[Deploy Application<br/>kubectl apply -f app-deployment.yaml]
    DeployApp --> WaitApp{App Ready?}
    
    WaitApp -->|No| CheckAppLogs[Check App logs]
    CheckAppLogs --> FixApp[Fix issues:<br/>- Permissions<br/>- Initialization<br/>- Image]
    FixApp --> RebuildImage[Rebuild & reload image]
    RebuildImage --> DeployApp
    
    WaitApp -->|Yes| VerifyAccess[Verify access<br/>http://minikube-ip:30500]
    VerifyAccess --> Success([Deployment Complete])
    
    style Start fill:#4CAF50
    style Success fill:#4CAF50
    style CheckVaultLogs fill:#FF9800
    style CheckAppLogs fill:#FF9800
    style FixVault fill:#F44336
    style FixApp fill:#F44336
```

## Performance Considerations

### Resource Allocation

```mermaid
graph LR
    subgraph "Application Pod"
        AppReq[Requests:<br/>CPU: 100m<br/>Memory: 128Mi]
        AppLim[Limits:<br/>CPU: 500m<br/>Memory: 256Mi]
    end
    
    subgraph "Vault Pod"
        VaultReq[Requests:<br/>CPU: 250m<br/>Memory: 256Mi]
        VaultLim[Limits:<br/>CPU: 500m<br/>Memory: 512Mi]
    end
    
    subgraph "Minikube"
        MinikubeRes[Resources:<br/>CPUs: 2<br/>Memory: 4096Mi]
    end
    
    MinikubeRes -->|Allocates| AppReq
    MinikubeRes -->|Allocates| VaultReq
    AppReq -.->|Can burst to| AppLim
    VaultReq -.->|Can burst to| VaultLim
    
    style MinikubeRes fill:#2196F3
    style AppReq fill:#4CAF50
    style VaultReq fill:#FF9800
```

## Monitoring & Observability

### Health Check Flow

```mermaid
sequenceDiagram
    participant K8s as Kubernetes
    participant Pod as Application Pod
    participant Health as /health Endpoint
    participant Ready as /ready Endpoint
    participant Vault as Vault Client
    
    loop Every 10s (Liveness)
        K8s->>Pod: HTTP GET /health
        Pod->>Health: Check health
        Health->>Vault: is_authenticated()
        Vault-->>Health: Auth status
        Health->>Health: test_database_connection()
        Health-->>Pod: 200 OK or 503
        Pod-->>K8s: Response
    end
    
    loop Every 5s (Readiness)
        K8s->>Pod: HTTP GET /ready
        Pod->>Ready: Check readiness
        Ready->>Ready: Check credentials != None
        Ready-->>Pod: 200 OK or 503
        Pod-->>K8s: Response
    end
    
    Note over K8s,Vault: Probes determine pod status<br/>and service routing
```

## Scaling Considerations

### Horizontal Scaling (Future)

```mermaid
graph TB
    subgraph "Current Architecture"
        Single[Single Replica<br/>Stateful rotation]
    end
    
    subgraph "Scaled Architecture (Future)"
        LB[Load Balancer]
        App1[App Replica 1]
        App2[App Replica 2]
        App3[App Replica 3]
        Redis[Redis/Shared State]
        Leader[Leader Election]
    end
    
    Single -.->|Scale to| LB
    LB -->|Distribute| App1
    LB -->|Distribute| App2
    LB -->|Distribute| App3
    App1 -->|Share state| Redis
    App2 -->|Share state| Redis
    App3 -->|Share state| Redis
    App1 -->|Coordinate| Leader
    App2 -->|Coordinate| Leader
    App3 -->|Coordinate| Leader
    
    style Single fill:#FF9800
    style LB fill:#4CAF50
```

## Technology Stack

```mermaid
mindmap
  root((Vault Secret<br/>Rotation Demo))
    Backend
      Python 3.11
      Flask 3.0
      Gunicorn
      HVAC SDK
      APScheduler
    Frontend
      HTML5
      CSS3
      JavaScript
      Server-Sent Events
    Infrastructure
      Kubernetes
      Minikube
      Podman/Docker
    Security
      HashiCorp Vault
      KV v2 Engine
      Non-root containers
    Storage
      PersistentVolume
      File storage
```

## References

- [HashiCorp Vault Architecture](https://developer.hashicorp.com/vault/docs/internals/architecture)
- [Kubernetes Architecture](https://kubernetes.io/docs/concepts/architecture/)
- [Flask Application Structure](https://flask.palletsprojects.com/en/3.0.x/)
- [Gunicorn Deployment](https://docs.gunicorn.org/en/stable/deploy.html)

---

**Last Updated**: 2026-02-26