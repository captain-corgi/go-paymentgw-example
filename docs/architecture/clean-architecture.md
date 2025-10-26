# Clean Architecture

## Overview

The Payment Gateway implements Clean Architecture principles to maintain separation of concerns, testability, and independence from frameworks and external dependencies.

## Clean Architecture Layers

```mermaid
graph TB
    subgraph "External Layer"
        UI[User Interfaces]
        DB[(Database)]
        ExtAPI[External APIs]
        Framework[Frameworks & Drivers]
    end
    
    subgraph "Interface Adapters Layer"
        Controllers[HTTP Handlers]
        Presenters[Response Formatters]
        Gateways[Repository Implementations]
    end
    
    subgraph "Application Business Rules"
        UseCases[Use Cases / Services]
    end
    
    subgraph "Enterprise Business Rules"
        Entities[Domain Entities]
        Interfaces[Domain Interfaces]
    end
    
    UI --> Controllers
    Controllers --> UseCases
    UseCases --> Entities
    UseCases --> Interfaces
    Gateways --> Interfaces
    Gateways --> DB
    Controllers --> ExtAPI
    
    style Entities fill:#4caf50
    style UseCases fill:#2196f3
    style Controllers fill:#ff9800
    style UI fill:#f44336
```

## Dependency Rule

```mermaid
graph LR
    External[External Layer<br/>Frameworks, DB, Web] 
    Interface[Interface Adapters<br/>Controllers, Gateways]
    Application[Application Layer<br/>Use Cases]
    Domain[Domain Layer<br/>Entities, Interfaces]
    
    External -.->|depends on| Interface
    Interface -.->|depends on| Application
    Application -.->|depends on| Domain
    
    style Domain fill:#4caf50
    style Application fill:#2196f3
    style Interface fill:#ff9800
    style External fill:#f44336
```

**Key Principle**: Dependencies only point inward. Inner layers have no knowledge of outer layers.

## Layer Breakdown

### 1. Domain Layer (`internal/domain`)

The innermost layer containing enterprise business rules.

```mermaid
graph TB
    subgraph "Domain Layer"
        subgraph "Entities"
            Payment[Payment Entity]
            Refund[Refund Entity]
            Transaction[Transaction Entity]
            Customer[Customer Entity]
        end
        
        subgraph "Value Objects"
            Money[Money]
            PaymentStatus[Payment Status]
            PaymentMethod[Payment Method]
            ProviderType[Provider Type]
        end
        
        subgraph "Interfaces"
            PaymentRepo[Payment Repository Interface]
            RefundRepo[Refund Repository Interface]
            Provider[Payment Provider Interface]
        end
        
        subgraph "Domain Logic"
            Validation[Business Validation]
            Rules[Business Rules]
            Errors[Domain Errors]
        end
    end
    
    Payment --> Money
    Payment --> PaymentStatus
    Payment --> PaymentMethod
    
    Validation --> Rules
    Rules --> Errors

    style "Entities" fill:#e8f5e9
    style "Value Objects" fill:#fff3e0
    style "Interfaces" fill:#e1f5fe
    style "Domain Logic" fill:#fce4ec
```

**Responsibilities**:
- Define core business entities
- Implement business rules and validation
- Define interfaces for external dependencies
- Remain framework-independent

**Key Classes**:
- `Payment`: Core payment entity with business logic
- `Refund`: Refund entity and rules
- `PaymentRepository`: Interface for payment persistence
- `PaymentProvider`: Interface for payment processing

### 2. Application Layer (`internal/application`)

Contains application-specific business rules and use cases.

```mermaid
graph TB
    subgraph "Application Layer"
        subgraph "Payment Service"
            CreatePayment[Create Payment Use Case]
            ProcessPayment[Process Payment Use Case]
            GetPayment[Get Payment Use Case]
            ListPayments[List Payments Use Case]
        end
        
        subgraph "Refund Service"
            CreateRefund[Create Refund Use Case]
            ProcessRefund[Process Refund Use Case]
            GetRefund[Get Refund Use Case]
        end
        
        subgraph "Webhook Service"
            HandleWebhook[Handle Webhook Use Case]
            VerifySignature[Verify Signature Use Case]
            ProcessEvent[Process Event Use Case]
        end
        
        subgraph "QR Service"
            GenerateQR[Generate QR Code Use Case]
        end
    end
    
    subgraph "Domain Layer"
        DomainInterfaces[Domain Interfaces]
        DomainEntities[Domain Entities]
    end
    
    CreatePayment --> DomainInterfaces
    ProcessPayment --> DomainInterfaces
    CreateRefund --> DomainInterfaces
    HandleWebhook --> DomainInterfaces
    GenerateQR --> DomainInterfaces
    
    CreatePayment --> DomainEntities
    ProcessPayment --> DomainEntities

    style "Payment Service" fill:#e3f2fd
    style "Refund Service" fill:#f3e5f5
    style "Webhook Service" fill:#fff3e0
    style "QR Service" fill:#e8f5e9
```

**Responsibilities**:
- Implement use cases
- Orchestrate domain objects
- Coordinate repository and provider calls
- Handle application-specific business logic
- Transaction management

**Key Services**:
- `PaymentService`: Payment use case orchestration
- `RefundService`: Refund use case orchestration
- `WebhookService`: Webhook processing logic
- `QRService`: QR code generation logic

### 3. Infrastructure Layer (`internal/infrastructure`)

Contains implementations of interfaces defined in the domain layer.

```mermaid
graph TB
    subgraph "Infrastructure Layer"
        subgraph "Database"
            PostgresConn[PostgreSQL Connection]
            PaymentRepoImpl[Payment Repository Implementation]
            RefundRepoImpl[Refund Repository Implementation]
        end
        
        subgraph "Payment Providers"
            StripeProvider[Stripe Provider Implementation]
            PayPalProvider[PayPal Provider Implementation]
            ZaloPayProvider[ZaloPay Provider Implementation]
            VNPayProvider[VNPay Provider Implementation]
            MockProvider[Mock Provider Implementation]
            ProviderFactory[Provider Factory]
        end
        
        subgraph "External Services"
            VietQRImpl[VietQR Implementation]
        end
    end
    
    subgraph "Domain Layer"
        PaymentRepoInterface[Payment Repository Interface]
        ProviderInterface[Payment Provider Interface]
    end
    
    PaymentRepoImpl -.->|implements| PaymentRepoInterface
    RefundRepoImpl -.->|implements| PaymentRepoInterface
    
    StripeProvider -.->|implements| ProviderInterface
    PayPalProvider -.->|implements| ProviderInterface
    ZaloPayProvider -.->|implements| ProviderInterface
    VNPayProvider -.->|implements| ProviderInterface
    MockProvider -.->|implements| ProviderInterface
    
    ProviderFactory --> StripeProvider
    ProviderFactory --> PayPalProvider
    ProviderFactory --> ZaloPayProvider
    ProviderFactory --> VNPayProvider
    ProviderFactory --> MockProvider

    style "Database" fill:#e1f5fe
    style "Payment Providers" fill:#f3e5f5
    style "External Services" fill:#fff3e0
```

**Responsibilities**:
- Implement domain interfaces
- Handle external API calls
- Manage database connections
- Provider-specific logic
- Data mapping (domain ↔ database)

**Key Components**:
- Repository implementations
- Payment provider implementations
- Provider factory
- Database connection management

### 4. Interface Layer (`internal/interface`)

Handles external communications and adapts data formats.

```mermaid
graph TB
    subgraph "Interface Layer"
        subgraph "HTTP"
            Router[Gin Router]
            
            subgraph "Handlers"
                PaymentHandler[Payment Handler]
                RefundHandler[Refund Handler]
                WebhookHandler[Webhook Handler]
                HealthHandler[Health Handler]
            end
            
            subgraph "Middleware"
                AuthMiddleware[Authentication]
                RateLimitMiddleware[Rate Limiting]
                LoggerMiddleware[Logging]
                RecoveryMiddleware[Recovery]
                TimeoutMiddleware[Timeout]
                CORSMiddleware[CORS]
            end
            
            subgraph "DTOs"
                RequestDTOs[Request DTOs]
                ResponseDTOs[Response DTOs]
            end
        end
    end
    
    subgraph "Application Layer"
        Services[Application Services]
    end
    
    Router --> Middleware
    Middleware --> Handlers
    Handlers --> RequestDTOs
    Handlers --> Services
    Services --> Handlers
    Handlers --> ResponseDTOs

    style "Handlers" fill:#fff3e0
    style "Middleware" fill:#f3e5f5
    style "DTOs" fill:#e8f5e9
```

**Responsibilities**:
- Handle HTTP requests/responses
- Request validation
- Data transformation (DTO ↔ domain)
- Error handling and formatting
- Middleware processing

**Key Components**:
- HTTP handlers
- Request/Response DTOs
- Middleware stack
- Router configuration

## Data Flow Through Layers

### Request Flow (Create Payment)

```mermaid
sequenceDiagram
    participant Client
    participant Router
    participant Middleware
    participant Handler
    participant DTO
    participant Service
    participant Domain
    participant Repository
    participant Provider
    participant Database
    participant ExternalAPI

    Client->>Router: POST /payments
    Router->>Middleware: Process request
    Middleware->>Middleware: Authenticate
    Middleware->>Middleware: Rate limit
    Middleware->>Middleware: Log request
    Middleware->>Handler: Forward to handler
    Handler->>DTO: Parse request
    DTO->>Handler: Validated DTO
    Handler->>Service: CreatePayment(dto)
    Service->>Domain: Create Payment entity
    Domain->>Domain: Validate business rules
    Domain->>Service: Return Payment
    Service->>Repository: Save(payment)
    Repository->>Database: INSERT payment
    Database->>Repository: Payment record
    Repository->>Service: Saved payment
    Service->>Provider: Charge(payment)
    Provider->>ExternalAPI: Create charge
    ExternalAPI->>Provider: Charge response
    Provider->>Service: Payment result
    Service->>Repository: Update(payment)
    Repository->>Database: UPDATE payment
    Service->>Handler: Return result
    Handler->>DTO: Map to response DTO
    DTO->>Handler: Response DTO
    Handler->>Middleware: Return response
    Middleware->>Client: JSON response
```

### Dependency Injection Flow

```mermaid
graph TB
    Main[main.go]
    
    subgraph "Dependency Setup"
        Config[Load Configuration]
        Logger[Initialize Logger]
        Tracer[Initialize Tracer]
        DB[Initialize Database]
        Repos[Create Repositories]
        Providers[Create Providers]
        Services[Create Services]
        Handlers[Create Handlers]
        Router[Setup Router]
    end
    
    Main --> Config
    Config --> Logger
    Config --> Tracer
    Config --> DB
    DB --> Repos
    Config --> Providers
    Repos --> Services
    Providers --> Services
    Services --> Handlers
    Handlers --> Router
    Router --> Main

    style Main fill:#4caf50
    style Config fill:#2196f3
    style Services fill:#ff9800
    style Handlers fill:#f44336
```

## Testing Strategy by Layer

```mermaid
graph TB
    subgraph "Test Pyramid"
        E2E[E2E Tests<br/>Full system integration]
        Integration[Integration Tests<br/>Database, External APIs]
        Unit[Unit Tests<br/>Business logic, use cases]
    end
    
    subgraph "Layer Testing"
        DomainTests[Domain Layer Tests<br/>Pure logic, no mocks]
        ApplicationTests[Application Tests<br/>Mocked repositories & providers]
        InfrastructureTests[Infrastructure Tests<br/>Real database, mocked APIs]
        InterfaceTests[Interface Tests<br/>httptest, mocked services]
    end
    
    Unit --> DomainTests
    Unit --> ApplicationTests
    Integration --> InfrastructureTests
    Integration --> InterfaceTests
    E2E --> E2E

    style DomainTests fill:#4caf50
    style ApplicationTests fill:#2196f3
    style InfrastructureTests fill:#ff9800
    style InterfaceTests fill:#f44336
```

### Testing Approach

| Layer          | Test Type   | Mocking                       | Coverage Goal |
| -------------- | ----------- | ----------------------------- | ------------- |
| Domain         | Unit        | None (pure logic)             | 100%          |
| Application    | Unit        | Mock repositories & providers | 100%          |
| Infrastructure | Integration | Mock external APIs            | 80%           |
| Interface      | Unit        | Mock services                 | 90%           |

## Benefits of Clean Architecture

### 1. Testability
- Business logic isolated from external dependencies
- Easy to mock interfaces
- Fast unit tests without database or network calls

### 2. Maintainability
- Clear separation of concerns
- Changes in one layer don't affect others
- Easy to understand and navigate

### 3. Flexibility
- Framework independence
- Database independence
- Easy to swap implementations

### 4. Scalability
- Stateless application layer
- Horizontal scaling friendly
- Clear boundaries for optimization

## SOLID Principles Application

### Single Responsibility Principle (SRP)
- Each layer has one reason to change
- Handlers only handle HTTP concerns
- Services only handle use case logic
- Repositories only handle data access

### Open/Closed Principle (OCP)
- Adding new providers doesn't modify existing code
- Provider factory pattern enables extension
- Middleware stack is extensible

### Liskov Substitution Principle (LSP)
- All payment providers implement same interface
- Providers are interchangeable
- Mock provider usable in tests

### Interface Segregation Principle (ISP)
- Small, focused interfaces
- `PaymentProvider` interface is minimal
- Clients don't depend on methods they don't use

### Dependency Inversion Principle (DIP)
- High-level modules don't depend on low-level modules
- Both depend on abstractions (interfaces)
- Domain layer defines interfaces, infrastructure implements

