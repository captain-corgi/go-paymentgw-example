# System Architecture

## Overview

The Payment Gateway system follows Clean Architecture principles with clear separation between layers and dependencies flowing inward. The system integrates with multiple payment providers (Stripe, PayPal, ZaloPay, VNPay) and uses PostgreSQL for persistence.

## High-Level Architecture

```mermaid
graph TB
    subgraph "Client Applications"
        WebApp[Web Application]
        MobileApp[Mobile Application]
        API_Client[API Client]
    end

    subgraph "Load Balancer"
        LB[Load Balancer/API Gateway]
    end

    subgraph "Payment Gateway API Cluster"
        API1[API Server Instance 1]
        API2[API Server Instance 2]
        API3[API Server Instance N]
    end

    subgraph "Data Layer"
        PG[(PostgreSQL Primary)]
        PG_Replica[(PostgreSQL Replica)]
    end

    subgraph "Monitoring & Observability"
        DD[Datadog Agent]
        Logs[Log Aggregation]
        Metrics[Metrics Collection]
    end

    subgraph "External Payment Providers"
        Stripe[Stripe API]
        PayPal[PayPal API]
        ZaloPay[ZaloPay API]
        VNPay[VNPay API]
    end

    WebApp --> LB
    MobileApp --> LB
    API_Client --> LB
    
    LB --> API1
    LB --> API2
    LB --> API3
    
    API1 --> PG
    API2 --> PG
    API3 --> PG
    
    API1 -.->|Read| PG_Replica
    API2 -.->|Read| PG_Replica
    API3 -.->|Read| PG_Replica
    
    API1 --> DD
    API2 --> DD
    API3 --> DD
    
    DD --> Logs
    DD --> Metrics
    
    API1 --> Stripe
    API1 --> PayPal
    API1 --> ZaloPay
    API1 --> VNPay
    
    Stripe -.->|Webhooks| LB
    PayPal -.->|Webhooks| LB
    ZaloPay -.->|Callbacks| LB
    VNPay -.->|IPN| LB

    style API1 fill:#e1f5ff
    style API2 fill:#e1f5ff
    style API3 fill:#e1f5ff
    style PG fill:#ffe1e1
    style DD fill:#fff4e1
```

## Component Architecture

```mermaid
graph TB
    subgraph "API Server"
        Router[Gin Router]
        
        subgraph "Middleware Layer"
            Auth[Authentication]
            RateLimit[Rate Limiter]
            Logger[Request Logger]
            Recovery[Panic Recovery]
            Timeout[Request Timeout]
            CORS[CORS Handler]
        end
        
        subgraph "Interface Layer"
            PaymentHandler[Payment Handler]
            RefundHandler[Refund Handler]
            WebhookHandler[Webhook Handler]
            HealthHandler[Health Handler]
        end
        
        subgraph "Application Layer"
            PaymentService[Payment Service]
            RefundService[Refund Service]
            WebhookService[Webhook Service]
            QRService[QR Code Service]
        end
        
        subgraph "Domain Layer"
            Entities[Domain Entities]
            Interfaces[Repository & Provider Interfaces]
            DomainErrors[Domain Errors]
        end
        
        subgraph "Infrastructure Layer"
            PaymentRepo[Payment Repository]
            RefundRepo[Refund Repository]
            
            ProviderFactory[Provider Factory]
            StripeProvider[Stripe Provider]
            PayPalProvider[PayPal Provider]
            ZaloPayProvider[ZaloPay Provider]
            VNPayProvider[VNPay Provider]
            MockProvider[Mock Provider]
            
            VietQR[VietQR Generator]
            PostgresDB[PostgreSQL Client]
        end
        
        subgraph "Shared Utilities"
            LoggerUtil[Logger]
            TracerUtil[Tracer]
            MetricsUtil[Metrics]
            ValidatorUtil[Validator]
            ErrorUtil[Error Handler]
        end
    end
    
    subgraph "External Systems"
        DB[(PostgreSQL)]
        DatadogAgent[Datadog Agent]
        StripeAPI[Stripe API]
        PayPalAPI[PayPal API]
        ZaloPayAPI[ZaloPay API]
        VNPayAPI[VNPay API]
    end
    
    Router --> Middleware Layer
    Middleware Layer --> Interface Layer
    Interface Layer --> Application Layer
    Application Layer --> Domain Layer
    Application Layer --> Infrastructure Layer
    Infrastructure Layer --> Domain Layer
    
    Infrastructure Layer --> Shared Utilities
    Interface Layer --> Shared Utilities
    Application Layer --> Shared Utilities
    
    PaymentRepo --> DB
    RefundRepo --> DB
    PostgresDB --> DB
    
    LoggerUtil --> DatadogAgent
    TracerUtil --> DatadogAgent
    MetricsUtil --> DatadogAgent
    
    StripeProvider --> StripeAPI
    PayPalProvider --> PayPalAPI
    ZaloPayProvider --> ZaloPayAPI
    VNPayProvider --> VNPayAPI

    style "Domain Layer" fill:#e8f5e9
    style "Application Layer" fill:#fff3e0
    style "Infrastructure Layer" fill:#e1f5fe
    style "Interface Layer" fill:#fce4ec
    style "Shared Utilities" fill:#f3e5f5
```

## Deployment Architecture

```mermaid
graph TB
    subgraph "Docker Compose Environment"
        subgraph "Application Container"
            App[Payment Gateway API]
            Migrate[Migration Tool]
        end
        
        subgraph "Database Container"
            Postgres[(PostgreSQL 15)]
            PGData[/data volume/]
        end
        
        subgraph "Monitoring Container"
            Datadog[Datadog Agent]
        end
        
        subgraph "Network"
            AppNetwork[app-network]
        end
    end
    
    subgraph "Configuration"
        EnvFile[.env file]
        ConfigYAML[config.yaml files]
    end
    
    subgraph "External Services"
        Internet[Internet]
        ProviderAPIs[Payment Provider APIs]
        DatadogCloud[Datadog Cloud]
    end
    
    App --> AppNetwork
    Postgres --> AppNetwork
    Datadog --> AppNetwork
    
    Migrate --> Postgres
    App --> Postgres
    App --> Datadog
    
    EnvFile -.-> App
    ConfigYAML -.-> App
    
    Postgres --> PGData
    
    Internet --> App
    App --> ProviderAPIs
    Datadog --> DatadogCloud

    style App fill:#4CAF50
    style Postgres fill:#2196F3
    style Datadog fill:#FF9800
```

## Data Flow Architecture

```mermaid
flowchart LR
    Client[Client Application]
    
    subgraph "API Gateway"
        Middleware{Middleware Stack}
        Handler[HTTP Handler]
    end
    
    subgraph "Business Logic"
        Service[Application Service]
        Domain[Domain Logic]
    end
    
    subgraph "Data Access"
        Repository[Repository]
        Provider[Payment Provider]
    end
    
    subgraph "External"
        Database[(Database)]
        ProviderAPI[Provider API]
    end
    
    Client -->|HTTP Request| Middleware
    Middleware -->|Validated| Handler
    Handler -->|DTO| Service
    Service -->|Domain Model| Domain
    Service --> Repository
    Service --> Provider
    Repository --> Database
    Provider --> ProviderAPI
    
    ProviderAPI -.->|Response| Provider
    Database -.->|Data| Repository
    Domain -.->|Validated| Service
    Service -.->|Result| Handler
    Handler -.->|JSON| Middleware
    Middleware -.->|HTTP Response| Client

    style Middleware fill:#ffeb3b
    style Handler fill:#ff9800
    style Service fill:#4caf50
    style Domain fill:#2196f3
```

## Security Architecture

```mermaid
graph TB
    subgraph "Security Layers"
        subgraph "Transport Security"
            TLS[TLS 1.3]
            HTTPS[HTTPS Only]
        end
        
        subgraph "Application Security"
            Auth[API Key Authentication]
            RateLimit[Rate Limiting]
            InputVal[Input Validation]
            CORS[CORS Policy]
        end
        
        subgraph "Data Security"
            Encryption[Data Encryption]
            DBEncryption[Encrypted DB Connection]
            SecretMgmt[Secret Management]
        end
        
        subgraph "Provider Security"
            WebhookSig[Webhook Signature Verification]
            APIKeys[Secure API Key Storage]
            CircuitBreaker[Circuit Breaker]
        end
        
        subgraph "Monitoring Security"
            AuditLog[Audit Logging]
            SecurityMetrics[Security Metrics]
            Alerting[Security Alerting]
        end
    end
    
    Client[Client] -->|HTTPS| TLS
    TLS --> Auth
    Auth --> RateLimit
    RateLimit --> InputVal
    InputVal --> Application[Application Logic]
    
    Application --> Encryption
    Encryption --> DBEncryption
    
    Application --> WebhookSig
    WebhookSig --> Provider[Payment Provider]
    
    Application --> AuditLog
    AuditLog --> SecurityMetrics
    SecurityMetrics --> Alerting

    style "Transport Security" fill:#f44336
    style "Application Security" fill:#ff9800
    style "Data Security" fill:#4caf50
    style "Provider Security" fill:#2196f3
    style "Monitoring Security" fill:#9c27b0
```

## Scalability Model

```mermaid
graph LR
    subgraph "Horizontal Scaling"
        LB[Load Balancer]
        API1[API Instance 1]
        API2[API Instance 2]
        API3[API Instance 3]
        APIN[API Instance N]
        
        LB --> API1
        LB --> API2
        LB --> API3
        LB --> APIN
    end
    
    subgraph "Database Scaling"
        Primary[(Primary DB)]
        Replica1[(Replica 1)]
        Replica2[(Replica 2)]
        
        Primary -.->|Replication| Replica1
        Primary -.->|Replication| Replica2
        
        API1 -->|Write| Primary
        API2 -->|Write| Primary
        API3 -->|Write| Primary
        
        API1 -.->|Read| Replica1
        API2 -.->|Read| Replica2
        API3 -.->|Read| Replica1
    end
    
    subgraph "Caching Layer"
        Cache[Redis Cache]
        API1 --> Cache
        API2 --> Cache
        API3 --> Cache
    end

    style API1 fill:#4caf50
    style API2 fill:#4caf50
    style API3 fill:#4caf50
    style APIN fill:#4caf50
```

## Technology Stack

| Layer                | Technology                | Purpose                            |
| -------------------- | ------------------------- | ---------------------------------- |
| **Language**         | Go 1.23+                  | Application runtime                |
| **Web Framework**    | Gin                       | HTTP server and routing            |
| **Database**         | PostgreSQL 15             | Primary data store                 |
| **Migration**        | golang-migrate            | Database migrations                |
| **Testing**          | go.uber.org/mock, testify | Unit and integration testing       |
| **Logging**          | Logrus                    | Structured logging                 |
| **Monitoring**       | Datadog APM               | Application performance monitoring |
| **Metrics**          | Datadog StatsD            | Metrics collection                 |
| **Configuration**    | Viper                     | Configuration management           |
| **Validation**       | go-playground/validator   | Input validation                   |
| **Containerization** | Docker, Docker Compose    | Container orchestration            |

## Design Principles

### 1. Clean Architecture
- Clear separation of concerns
- Dependency inversion principle
- Domain-centric design
- Testable business logic

### 2. SOLID Principles
- Single Responsibility
- Open/Closed
- Liskov Substitution
- Interface Segregation
- Dependency Inversion

### 3. 12-Factor App
- Codebase: Single codebase tracked in Git
- Dependencies: Explicit dependency declaration
- Config: Environment-based configuration
- Backing Services: Treat databases and providers as attached resources
- Build, Release, Run: Separate build and run stages
- Processes: Stateless processes
- Port Binding: Self-contained service
- Concurrency: Scale via process model
- Disposability: Fast startup and graceful shutdown
- Dev/Prod Parity: Keep environments similar
- Logs: Treat logs as event streams
- Admin Processes: Run admin tasks as one-off processes

## Key Architectural Decisions

### 1. Clean Architecture Pattern
**Decision**: Use Clean Architecture with four layers (Domain, Application, Infrastructure, Interface)

**Rationale**:
- Separation of concerns
- Testability
- Flexibility to change infrastructure
- Framework independence

### 2. Provider Strategy Pattern
**Decision**: Use factory pattern for payment provider abstraction

**Rationale**:
- Easy to add new providers
- Consistent interface across providers
- Runtime provider switching
- Simplified testing with mock provider

### 3. PostgreSQL as Primary Database
**Decision**: Use PostgreSQL for all persistence

**Rationale**:
- ACID compliance for financial transactions
- Rich feature set (JSONB, full-text search)
- Excellent performance
- Strong community support

### 4. Docker Compose for Deployment
**Decision**: Use Docker Compose for containerization

**Rationale**:
- Consistent environments
- Easy local development
- Portable deployment
- Service isolation

### 5. Datadog for Observability
**Decision**: Use Datadog for monitoring, logging, and tracing

**Rationale**:
- Unified observability platform
- Distributed tracing support
- Real-time metrics
- Alerting capabilities

