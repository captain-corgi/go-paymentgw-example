# Component Diagram

## System Components Overview

```mermaid
graph TB
    subgraph "Actors"
        Customer[Customer<br/>End user making payments]
        Merchant[Merchant<br/>Business receiving payments]
    end
    
    subgraph "Payment Gateway System"
        PaymentGW[Payment Gateway<br/>Processes payments across multiple providers]
    end
    
    subgraph "External Payment Providers"
        Stripe[Stripe<br/>International payment processing]
        PayPal[PayPal<br/>International payment processing]
        ZaloPay[ZaloPay<br/>Vietnam local payment processing]
        VNPay[VNPay<br/>Vietnam local payment processing]
    end
    
    subgraph "Monitoring"
        Datadog[Datadog<br/>Monitoring and observability]
    end
    
    Customer -->|Makes payments<br/>HTTPS| PaymentGW
    Merchant -->|Manages payments<br/>HTTPS| PaymentGW
    
    PaymentGW -->|Processes payments<br/>HTTPS/REST| Stripe
    PaymentGW -->|Processes payments<br/>HTTPS/REST| PayPal
    PaymentGW -->|Processes payments<br/>HTTPS/REST| ZaloPay
    PaymentGW -->|Processes payments<br/>HTTPS/REST| VNPay
    
    Stripe -.->|Sends webhooks<br/>HTTPS| PaymentGW
    PayPal -.->|Sends webhooks<br/>HTTPS| PaymentGW
    ZaloPay -.->|Sends callbacks<br/>HTTPS| PaymentGW
    VNPay -.->|Sends IPN<br/>HTTPS| PaymentGW
    
    PaymentGW -->|Sends metrics & traces<br/>UDP/TCP| Datadog
    
    style PaymentGW fill:#4caf50
    style Stripe fill:#6772e5
    style PayPal fill:#0070ba
    style ZaloPay fill:#0068ff
    style VNPay fill:#e30613
    style Datadog fill:#632ca6
```

## Container Diagram

```mermaid
graph TB
    subgraph "Payment Gateway System"
        WebApp[Web Application<br/>Gin Framework<br/>Go 1.23+]
        
        subgraph "Application Services"
            PaymentSvc[Payment Service]
            RefundSvc[Refund Service]
            WebhookSvc[Webhook Service]
            QRSvc[QR Code Service]
        end
        
        subgraph "Domain Core"
            Entities[Domain Entities<br/>Payment, Refund, Transaction]
            Interfaces[Domain Interfaces<br/>Repository, Provider]
        end
        
        subgraph "Infrastructure"
            Repos[Repositories<br/>PostgreSQL Access]
            Providers[Provider Implementations<br/>Stripe, PayPal, ZaloPay, VNPay]
            QRGen[VietQR Generator]
        end
        
        subgraph "Shared Utilities"
            Logger[Logger<br/>Logrus]
            Tracer[Tracer<br/>Datadog APM]
            Metrics[Metrics<br/>Datadog StatsD]
            Validator[Validator]
        end
    end
    
    subgraph "External Systems"
        DB[(PostgreSQL<br/>Database)]
        StripeAPI[Stripe API]
        PayPalAPI[PayPal API]
        ZaloPayAPI[ZaloPay API]
        VNPayAPI[VNPay API]
        DatadogAgent[Datadog Agent]
    end
    
    WebApp --> PaymentSvc
    WebApp --> RefundSvc
    WebApp --> WebhookSvc
    WebApp --> QRSvc
    
    PaymentSvc --> Entities
    PaymentSvc --> Interfaces
    RefundSvc --> Entities
    RefundSvc --> Interfaces
    WebhookSvc --> Entities
    
    PaymentSvc --> Repos
    PaymentSvc --> Providers
    RefundSvc --> Repos
    RefundSvc --> Providers
    WebhookSvc --> Repos
    QRSvc --> QRGen
    
    WebApp --> Logger
    PaymentSvc --> Logger
    PaymentSvc --> Tracer
    PaymentSvc --> Metrics
    
    Repos --> DB
    Providers --> StripeAPI
    Providers --> PayPalAPI
    Providers --> ZaloPayAPI
    Providers --> VNPayAPI
    
    Logger --> DatadogAgent
    Tracer --> DatadogAgent
    Metrics --> DatadogAgent

    style WebApp fill:#4caf50
    style "Application Services" fill:#2196f3
    style "Domain Core" fill:#ff9800
    style "Infrastructure" fill:#9c27b0
    style "External Systems" fill:#f44336
```

## Component Interactions

### Payment Processing Components

```mermaid
graph LR
    subgraph "Client Layer"
        Client[HTTP Client]
    end
    
    subgraph "Interface Layer"
        Router[Gin Router]
        Middleware[Middleware Stack]
        PaymentHandler[Payment Handler]
    end
    
    subgraph "Application Layer"
        PaymentService[Payment Service]
    end
    
    subgraph "Domain Layer"
        PaymentEntity[Payment Entity]
        PaymentRepoInterface[Payment Repository Interface]
        ProviderInterface[Provider Interface]
    end
    
    subgraph "Infrastructure Layer"
        PaymentRepo[Payment Repository Impl]
        ProviderFactory[Provider Factory]
        StripeProvider[Stripe Provider]
        PayPalProvider[PayPal Provider]
        ZaloPayProvider[ZaloPay Provider]
        VNPayProvider[VNPay Provider]
    end
    
    subgraph "External"
        Database[(PostgreSQL)]
        ProviderAPI[Provider APIs]
    end
    
    Client --> Router
    Router --> Middleware
    Middleware --> PaymentHandler
    PaymentHandler --> PaymentService
    PaymentService --> PaymentEntity
    PaymentService --> PaymentRepoInterface
    PaymentService --> ProviderInterface
    
    PaymentRepo -.->|implements| PaymentRepoInterface
    StripeProvider -.->|implements| ProviderInterface
    PayPalProvider -.->|implements| ProviderInterface
    ZaloPayProvider -.->|implements| ProviderInterface
    VNPayProvider -.->|implements| ProviderInterface
    
    ProviderFactory --> StripeProvider
    ProviderFactory --> PayPalProvider
    ProviderFactory --> ZaloPayProvider
    ProviderFactory --> VNPayProvider
    
    PaymentService --> PaymentRepo
    PaymentService --> ProviderFactory
    
    PaymentRepo --> Database
    StripeProvider --> ProviderAPI
    PayPalProvider --> ProviderAPI
    ZaloPayProvider --> ProviderAPI
    VNPayProvider --> ProviderAPI

    style PaymentService fill:#2196f3
    style PaymentEntity fill:#4caf50
    style PaymentRepo fill:#9c27b0
    style ProviderFactory fill:#ff9800
```

### Webhook Processing Components

```mermaid
graph TB
    subgraph "Webhook Flow"
        ProviderWebhook[Provider Webhook]
        Router[Gin Router]
        WebhookMiddleware[Webhook Middleware]
        WebhookHandler[Webhook Handler]
        WebhookService[Webhook Service]
        
        subgraph "Provider-Specific Verification"
            StripeVerifier[Stripe Signature Verifier]
            PayPalVerifier[PayPal Signature Verifier]
            ZaloPayVerifier[ZaloPay MAC Verifier]
            VNPayVerifier[VNPay HMAC Verifier]
        end
        
        PaymentRepo[Payment Repository]
        RefundRepo[Refund Repository]
        Database[(PostgreSQL)]
    end
    
    ProviderWebhook --> Router
    Router --> WebhookMiddleware
    WebhookMiddleware --> WebhookHandler
    WebhookHandler --> WebhookService
    
    WebhookService --> StripeVerifier
    WebhookService --> PayPalVerifier
    WebhookService --> ZaloPayVerifier
    WebhookService --> VNPayVerifier
    
    WebhookService --> PaymentRepo
    WebhookService --> RefundRepo
    
    PaymentRepo --> Database
    RefundRepo --> Database

    style WebhookService fill:#2196f3
    style "Provider-Specific Verification" fill:#ff9800
    style Database fill:#f44336
```

## Package Dependencies

```mermaid
graph TD
    subgraph "cmd"
        ServerMain[cmd/server/main.go]
        MigrateMain[cmd/migrate/main.go]
    end
    
    subgraph "pkg - Shared Utilities"
        Logger[pkg/logger]
        Tracer[pkg/tracer]
        Metrics[pkg/metrics]
        Validator[pkg/validator]
        Errors[pkg/errors]
    end
    
    subgraph "internal/domain"
        Entities[entities/]
        Repository[repository/]
        Provider[provider/]
        DomainErrors[errors.go]
    end
    
    subgraph "internal/application"
        PaymentApp[payment/]
        RefundApp[refund/]
        WebhookApp[webhook/]
    end
    
    subgraph "internal/infrastructure"
        Database[database/]
        ProviderImpl[provider/stripe,paypal,etc]
        QRCode[qrcode/]
    end
    
    subgraph "internal/interface"
        HTTP[http/]
        Handler[http/handler/]
        Middleware[http/middleware/]
        DTO[http/dto/]
    end
    
    subgraph "config"
        Config[config.go]
    end
    
    ServerMain --> Config
    ServerMain --> Logger
    ServerMain --> HTTP
    ServerMain --> PaymentApp
    ServerMain --> RefundApp
    ServerMain --> Database
    ServerMain --> ProviderImpl
    
    MigrateMain --> Config
    MigrateMain --> Logger
    
    HTTP --> Handler
    HTTP --> Middleware
    HTTP --> DTO
    
    Handler --> PaymentApp
    Handler --> RefundApp
    Handler --> WebhookApp
    Handler --> Logger
    
    PaymentApp --> Entities
    PaymentApp --> Repository
    PaymentApp --> Provider
    PaymentApp --> Logger
    PaymentApp --> Tracer
    PaymentApp --> Metrics
    
    RefundApp --> Entities
    RefundApp --> Repository
    RefundApp --> Provider
    
    WebhookApp --> Entities
    WebhookApp --> Repository
    
    Database -.->|implements| Repository
    ProviderImpl -.->|implements| Provider
    
    Middleware --> Logger
    Middleware --> Tracer
    Middleware --> Validator
    Middleware --> Errors

    style "internal/domain" fill:#4caf50
    style "internal/application" fill:#2196f3
    style "internal/infrastructure" fill:#9c27b0
    style "internal/interface" fill:#ff9800
```

## Middleware Component Stack

```mermaid
graph TD
    Request[Incoming HTTP Request]
    
    subgraph "Middleware Chain"
        Recovery[Recovery Middleware<br/>Panic handler]
        RequestID[Request ID Middleware<br/>Generate correlation ID]
        Logger[Logger Middleware<br/>Log request/response]
        Tracer[Tracer Middleware<br/>Datadog APM span]
        Auth[Authentication Middleware<br/>Verify API key]
        CORS[CORS Middleware<br/>Handle CORS]
        RateLimit[Rate Limit Middleware<br/>Limit requests]
        Timeout[Timeout Middleware<br/>Request timeout]
        Validator[Validator Middleware<br/>Input validation]
    end
    
    Handler[Route Handler]
    Response[HTTP Response]
    
    Request --> Recovery
    Recovery --> RequestID
    RequestID --> Logger
    Logger --> Tracer
    Tracer --> Auth
    Auth --> CORS
    CORS --> RateLimit
    RateLimit --> Timeout
    Timeout --> Validator
    Validator --> Handler
    Handler --> Response

    style Recovery fill:#f44336
    style Logger fill:#2196f3
    style Auth fill:#4caf50
    style RateLimit fill:#ff9800
```

## Provider Factory Component

```mermaid
graph TB
    Config[Configuration<br/>Provider Type]
    
    Factory[Provider Factory]
    
    subgraph "Provider Implementations"
        Stripe[Stripe Provider<br/>- Charge<br/>- Refund<br/>- VerifyWebhook]
        PayPal[PayPal Provider<br/>- Charge<br/>- Refund<br/>- VerifyWebhook]
        ZaloPay[ZaloPay Provider<br/>- Charge<br/>- Refund<br/>- VerifyWebhook]
        VNPay[VNPay Provider<br/>- Charge<br/>- Refund<br/>- VerifyWebhook]
        Mock[Mock Provider<br/>- Charge<br/>- Refund<br/>- VerifyWebhook]
    end
    
    Interface[PaymentProvider Interface]
    
    Config --> Factory
    Factory -->|stripe| Stripe
    Factory -->|paypal| PayPal
    Factory -->|zalopay| ZaloPay
    Factory -->|vnpay| VNPay
    Factory -->|mock| Mock
    
    Stripe -.->|implements| Interface
    PayPal -.->|implements| Interface
    ZaloPay -.->|implements| Interface
    VNPay -.->|implements| Interface
    Mock -.->|implements| Interface

    style Factory fill:#ff9800
    style Interface fill:#4caf50
    style "Provider Implementations" fill:#2196f3
```

## Observability Components

```mermaid
graph TB
    subgraph "Application Components"
        Handler[HTTP Handlers]
        Service[Application Services]
        Repository[Repositories]
        Provider[Payment Providers]
    end
    
    subgraph "Observability Stack"
        Logger[Logger<br/>Logrus]
        Tracer[Tracer<br/>Datadog APM]
        Metrics[Metrics<br/>Datadog StatsD]
    end
    
    subgraph "Monitoring Backend"
        DatadogAgent[Datadog Agent]
        DatadogCloud[Datadog Cloud]
    end
    
    Handler --> Logger
    Handler --> Tracer
    Handler --> Metrics
    
    Service --> Logger
    Service --> Tracer
    Service --> Metrics
    
    Repository --> Logger
    Repository --> Metrics
    
    Provider --> Logger
    Provider --> Tracer
    Provider --> Metrics
    
    Logger --> DatadogAgent
    Tracer --> DatadogAgent
    Metrics --> DatadogAgent
    
    DatadogAgent --> DatadogCloud

    style "Observability Stack" fill:#ff9800
    style DatadogAgent fill:#9c27b0
    style DatadogCloud fill:#f44336
```

## Component Deployment View

```mermaid
graph TB
    subgraph "Docker Host"
        subgraph "App Container"
            Server[API Server Process]
            Config[Configuration Files]
        end
        
        subgraph "Database Container"
            PostgreSQL[(PostgreSQL)]
            DataVolume[/pgdata volume/]
        end
        
        subgraph "Datadog Container"
            DDAgent[Datadog Agent]
        end
        
        subgraph "Network"
            AppNetwork[Docker Network<br/>app-network]
        end
    end
    
    subgraph "External"
        Client[HTTP Clients]
        Providers[Payment Providers]
        DDCloud[Datadog Cloud]
    end
    
    Server --> AppNetwork
    PostgreSQL --> AppNetwork
    DDAgent --> AppNetwork
    
    PostgreSQL --> DataVolume
    Config -.-> Server
    
    Client --> Server
    Server --> PostgreSQL
    Server --> DDAgent
    Server --> Providers
    
    DDAgent --> DDCloud

    style Server fill:#4caf50
    style PostgreSQL fill:#2196f3
    style DDAgent fill:#ff9800
    style AppNetwork fill:#9c27b0
```

## Key Components Summary

| Component                    | Responsibility                                        | Technology                          |
| ---------------------------- | ----------------------------------------------------- | ----------------------------------- |
| **Gin Router**               | HTTP routing and request handling                     | Gin Framework                       |
| **Middleware Stack**         | Cross-cutting concerns (auth, logging, rate limiting) | Custom middleware                   |
| **Payment Service**          | Payment use case orchestration                        | Go application code                 |
| **Refund Service**           | Refund use case orchestration                         | Go application code                 |
| **Webhook Service**          | Webhook processing and verification                   | Go application code                 |
| **Payment Repository**       | Payment data persistence                              | PostgreSQL                          |
| **Provider Factory**         | Payment provider instantiation                        | Factory pattern                     |
| **Provider Implementations** | External payment API integration                      | Stripe, PayPal, ZaloPay, VNPay SDKs |
| **Logger**                   | Structured logging                                    | Logrus                              |
| **Tracer**                   | Distributed tracing                                   | Datadog APM                         |
| **Metrics**                  | Metrics collection                                    | Datadog StatsD                      |
| **Config Loader**            | Configuration management                              | Viper                               |
| **VietQR Generator**         | QR code generation                                    | go-qrcode                           |

