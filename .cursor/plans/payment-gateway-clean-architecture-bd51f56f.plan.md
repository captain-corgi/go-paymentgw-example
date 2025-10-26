<!-- bd51f56f-c78e-4dc9-8956-8861f74bf110 1bb9f173-38aa-4361-86a8-87a80a16ff47 -->
# Payment Gateway with Clean Architecture

## Architecture Layers

### 1. Domain Layer (`internal/domain`)

- **Entities**: Payment, Refund, Transaction, Customer
- **Value Objects**: Money, PaymentStatus, PaymentMethod, ProviderType
- **Repository Interfaces**: PaymentRepository, RefundRepository
- **Provider Interface**: PaymentProvider (strategy pattern for switching providers)
- **Domain errors and validation logic**

### 2. Application Layer (`internal/application`)

- **Payment Use Cases**: CreatePayment, ProcessPayment, GetPaymentStatus, ListPayments
- **Refund Use Cases**: CreateRefund, ProcessRefund, GetRefundStatus
- **Webhook Use Cases**: HandleWebhook (validate and process provider webhooks)
- **Business rules and orchestration logic**

### 3. Infrastructure Layer (`internal/infrastructure`)

- **Database**: PostgreSQL repository implementations
- **Payment Providers**:
  - `provider/stripe`: Stripe API integration (international)
  - `provider/paypal`: PayPal API integration (international)
  - `provider/zalopay`: ZaloPay API integration (Vietnam local)
  - `provider/vnpay`: VNPay API integration (Vietnam local)
  - `provider/mock`: Mock provider for testing
- **Provider Factory**: Create provider instances based on configuration (supports switching between all 5 providers)
- **QR Code Service**: VietQR implementation for bank transfer QR codes
- **Migrations**: Database schema setup

### 4. Interface Layer (`internal/interface`)

- **HTTP**: Gin handlers for REST API
  - Payment endpoints: POST /payments, GET /payments/:id, GET /payments
  - Refund endpoints: POST /refunds, GET /refunds/:id
  - Webhook endpoints: POST /webhooks/stripe, POST /webhooks/paypal
- **DTOs**: Request/Response models
- **Middleware**: 
  - Request logging with Datadog tracing
  - Rate limiting (per IP/per user)
  - Request timeout
  - Error handling and recovery
  - CORS
  - Request ID generation
  - Security headers
- **Server Features**:
  - Graceful shutdown (handle SIGTERM/SIGINT)
  - Health check endpoints (/health, /ready)
  - Metrics endpoint (/metrics)
  - Read/Write timeouts
  - Max request body size limits
  - Request ID propagation

### 5. Configuration (`config`)

**Using Viper for Configuration Management**

**Multi-Environment Support:**

- Environment-specific YAML files: `config.{env}.yaml`
- Supported environments: `dev`, `sit`, `uat`, `nft`, `stg`, `prd`
- Switch environment via `ENV` environment variable (e.g., `ENV=dev`)
- Fallback to `config.yaml` for common/default settings

**config/config.go** structure:

- Load base config from `config.yaml`
- Override with environment-specific config from `config.{ENV}.yaml`
- Override with environment variables (highest priority)
- Configuration validation on startup using `validator` tags

**Configuration Files:**

```
config/
├── config.yaml (base/common configuration)
├── config.dev.yaml (development overrides)
├── config.sit.yaml (system integration test overrides)
├── config.uat.yaml (user acceptance test overrides)
├── config.nft.yaml (non-functional test overrides)
├── config.stg.yaml (staging overrides)
├── config.prd.yaml (production overrides)
└── config.go (config loader)
```

**Configuration Sections:**

1. **Server Config**

   - Port
   - Environment (dev/sit/uat/nft/stg/prd)
   - Timeout settings
   - CORS settings

2. **Database Config**

   - Host, Port, User, Password, Database name
   - Max connections, idle connections
   - Connection timeout
   - SSL mode

3. **Payment Provider Config**

   - Active provider (stripe/paypal/mock)
   - Stripe: API Key, Webhook Secret
   - PayPal: Client ID, Client Secret, Mode (sandbox/live), Webhook ID

4. **Datadog Config**

   - Enabled (true/false)
   - Agent host, port
   - Service name
   - Environment tag
   - APM trace sampling rate

5. **Application Config**

   - Log level (debug/info/warn/error)
   - Request timeout
   - Idempotency key expiration
   - Rate limiting settings

**Viper Features Used:**

- `viper.SetConfigName()` and `viper.AddConfigPath()` for YAML loading
- `viper.MergeInConfig()` for environment-specific overrides
- `viper.AutomaticEnv()` for environment variables override
- `viper.Unmarshal()` to populate config struct
- Environment variable prefix: `PAYMENTGW_` (e.g., `PAYMENTGW_SERVER_PORT=8080`)

## Key Dependencies & Libraries

### Payment Providers

**International Providers:**

- **Stripe**: `github.com/stripe/stripe-go/v76` (official Stripe Go library)
- **PayPal**: `github.com/logpacker/PayPal-Go-SDK` (PayPal REST API SDK)

**Vietnam Local Providers:**

- **ZaloPay**: 
  - `github.com/zpmep/hmacutil` (HMAC utilities for MAC signature)
  - `github.com/zpmep/rsautil` (RSA utilities for encryption)
  - API Documentation: https://developer.zalopay.vn
  - **Features to implement:**
    - Order creation with MAC signature
    - Callback/IPN handling with signature verification
    - Refund processing
    - Query order status

- **VNPay**: 
  - `github.com/lehuygiang28/vnpay` (third-party VNPay Go client)
  - API Documentation: VNPay merchant portal
  - **Features to implement:**
    - Payment URL generation with HMAC SHA256 signature
    - IPN (Instant Payment Notification) callback handling
    - Payment verification with signature validation
    - Refund processing
    - Query transaction status

**QR Code & Bank Transfer:**

- **VietQR**: 
  - `github.com/skip2/go-qrcode` (QR code generation)
  - VietQR standard compliance (format: bank code, account number, amount, description)
  - Integration with ZaloPay and VNPay for QR-based payments

### HTTP Framework

- **Gin**: `github.com/gin-gonic/gin` (web framework)

### Database

- **PostgreSQL Driver**: `github.com/lib/pq` or `github.com/jackc/pgx/v5`
- **Migration Tool**: `github.com/golang-migrate/migrate/v4` (database migrations)

### Testing

- **Gomock**: `go.uber.org/mock` (mocking framework - uber-go/mock is the maintained fork of golang/mock)
- **Mockgen**: `go.uber.org/mock/mockgen` (mock generation tool)
- **Testify**: `github.com/stretchr/testify` (assertions and test utilities)

### Logging & Monitoring

- **Logrus**: `github.com/sirupsen/logrus` (structured logging)
- **Datadog Tracer**: `gopkg.in/DataDog/dd-trace-go.v1` (Datadog APM tracing)
- **Datadog StatsD**: `github.com/DataDog/datadog-go/v5/statsd` (Datadog metrics)

### Configuration & Utilities

- **Viper**: `github.com/spf13/viper` (configuration management)
- **UUID**: `github.com/google/uuid` (UUID generation for idempotency keys)
- **Validator**: `github.com/go-playground/validator/v10` (struct validation)

## Project Structure

```
go-paymentgw-example/
├── docs/
│   ├── requirements/
│   │   ├── functional-requirements.md
│   │   └── non-functional-requirements.md
│   ├── architecture/
│   │   ├── system-architecture.md (with Mermaid diagrams)
│   │   ├── clean-architecture.md (with Mermaid diagrams)
│   │   ├── component-diagram.md (with Mermaid)
│   │   └── database-erd.md (with Mermaid)
│   ├── api/
│   │   ├── openapi.yaml (OpenAPI/Swagger spec)
│   │   └── api-endpoints.md (endpoint documentation with examples)
│   ├── providers/
│   │   ├── stripe-integration.md
│   │   ├── paypal-integration.md
│   │   ├── zalopay-integration.md
│   │   ├── vnpay-integration.md
│   │   └── vietqr-specification.md
│   ├── security/
│   │   ├── authentication.md
│   │   ├── webhook-verification.md
│   │   └── pci-compliance.md
│   ├── testing/
│   │   ├── test-plan.md
│   │   └── test-strategy.md
│   ├── deployment/
│   │   ├── docker-compose-setup.md
│   │   └── environment-configuration.md
│   └── sequences/
│       ├── payment-flow-stripe.md (Mermaid sequence diagram)
│       ├── payment-flow-paypal.md (Mermaid sequence diagram)
│       ├── payment-flow-zalopay.md (Mermaid sequence diagram)
│       └── payment-flow-vnpay.md (Mermaid sequence diagram)
├── cmd/
│   ├── server/
│   │   └── main.go (HTTP server entry point, DI setup)
│   └── migrate/
│       └── main.go (database migration entry point)
├── pkg/
│   ├── logger/
│   │   ├── logger.go (logrus + datadog wrapper)
│   │   └── logger_test.go
│   ├── tracer/
│   │   ├── tracer.go (datadog APM tracer wrapper)
│   │   └── tracer_test.go
│   ├── metrics/
│   │   ├── metrics.go (datadog statsd wrapper)
│   │   └── metrics_test.go
│   ├── validator/
│   │   ├── validator.go (custom validation utilities)
│   │   └── validator_test.go
│   └── errors/
│       ├── errors.go (common error types and handlers)
│       └── errors_test.go
├── internal/
│   ├── domain/
│   │   ├── entities/
│   │   │   ├── payment.go
│   │   │   ├── payment_test.go
│   │   │   ├── refund.go
│   │   │   └── refund_test.go
│   │   ├── repository/
│   │   │   ├── payment_repository.go (interface)
│   │   │   ├── refund_repository.go (interface)
│   │   │   └── mocks/ (generated via //go:generate)
│   │   ├── provider/
│   │   │   ├── payment_provider.go (interface)
│   │   │   └── mocks/ (generated via //go:generate)
│   │   └── errors.go
│   ├── application/
│   │   ├── payment/
│   │   │   ├── service.go (use cases)
│   │   │   ├── service_test.go
│   │   │   └── mocks/ (generated via //go:generate)
│   │   ├── refund/
│   │   │   ├── service.go
│   │   │   ├── service_test.go
│   │   │   └── mocks/ (generated via //go:generate)
│   │   └── webhook/
│   │       ├── service.go
│   │       └── service_test.go
│   ├── infrastructure/
│   │   ├── database/
│   │   │   ├── postgres.go (connection)
│   │   │   ├── payment_repository.go (implementation)
│   │   │   ├── payment_repository_test.go
│   │   │   ├── refund_repository.go (implementation)
│   │   │   └── refund_repository_test.go
│   │   ├── provider/
│   │   │   ├── stripe/
│   │   │   │   ├── stripe.go (Stripe implementation)
│   │   │   │   └── stripe_test.go
│   │   │   ├── paypal/
│   │   │   │   ├── paypal.go (PayPal implementation)
│   │   │   │   └── paypal_test.go
│   │   │   ├── zalopay/
│   │   │   │   ├── zalopay.go (ZaloPay implementation)
│   │   │   │   ├── zalopay_test.go
│   │   │   │   └── signature.go (MAC signature utilities)
│   │   │   ├── vnpay/
│   │   │   │   ├── vnpay.go (VNPay implementation)
│   │   │   │   ├── vnpay_test.go
│   │   │   │   └── signature.go (HMAC SHA256 utilities)
│   │   │   ├── mock/
│   │   │   │   ├── mock.go (Mock provider for testing)
│   │   │   │   └── mock_test.go
│   │   │   └── factory.go (Provider factory pattern)
│   │   └── qrcode/
│   │       ├── vietqr.go (VietQR implementation)
│   │       └── vietqr_test.go
│   └── interface/
│       └── http/
│           ├── handler/
│           │   ├── payment_handler.go
│           │   ├── payment_handler_test.go
│           │   ├── refund_handler.go
│           │   ├── refund_handler_test.go
│           │   ├── webhook_handler.go
│           │   └── webhook_handler_test.go
│           ├── middleware/
│           │   ├── error_handler.go
│           │   └── logger.go
│           ├── dto/
│           │   ├── payment.go (request/response)
│           │   └── refund.go
│           └── router.go
├── config/
│   └── config.go
├── migrations/
│   ├── 001_create_payments_table.sql
│   └── 002_create_refunds_table.sql
├── Dockerfile
├── docker-compose.yml
├── Makefile (generate mocks, run tests, coverage)
├── go.mod
├── .env.example
└── README.md
```

## Docker Compose Setup

### Services

1. **API Server** (`app`)

   - Built from Dockerfile
   - Exposes port 8080
   - Depends on PostgreSQL
   - Environment variables for database and payment providers

2. **PostgreSQL** (`postgres`)

   - Official PostgreSQL image
   - Port 5432
   - Persistent volume for data
   - Health checks

3. **Migration** (`migrate`)

   - Runs migrations on startup
   - Uses `cmd/migrate/main.go` entry point
   - Exits after successful migration

### Dockerfile

- Multi-stage build (builder + runtime)
- Builds both `cmd/server` and `cmd/migrate`
- Minimal runtime image using alpine

## Database Migration Entry Point

**cmd/migrate/main.go** features:

- Run migrations up/down
- Support for migration versioning
- Use `golang-migrate/migrate` library
- Connection string from environment variables
- Graceful error handling and logging

## Testing Strategy (TDD Approach)

- **Test-Driven Development**: Write tests BEFORE implementation for all layers
- **Table-Driven Tests**: Use Go's table-driven testing pattern for comprehensive coverage
- **Mock Generation**: Use `//go:generate gomock` directives in interface files
- **Mock Location**: Mocks generated in `mocks/` subdirectory within each test package
- **Coverage Goal**: 100% unit test coverage for business logic
- **Mock Targets**: Repository interfaces, provider interfaces, and application service interfaces

## Implementation Steps (TDD)

0. **Documentation & Design (SDLC)**

   - Create comprehensive system documentation following SDLC phases
   - **Requirements Documentation**:
     - Functional requirements (payment processing, refunds, webhooks, QR codes)
     - Non-functional requirements (performance, scalability, security)
     - API specifications (endpoints, request/response formats)
   - **Architecture Design Documentation**:
     - System architecture diagram (Mermaid)
     - Clean architecture layers diagram (Mermaid)
     - Component interaction diagrams (Mermaid)
     - Database schema (ERD with Mermaid)
     - Sequence diagrams for payment flows (Mermaid)
   - **Infrastructure Documentation**:
     - Deployment architecture (Docker Compose setup)
     - Environment configuration guide
     - CI/CD pipeline design
   - **Provider Integration Documentation**:
     - Stripe integration flow and requirements
     - PayPal integration flow and requirements
     - ZaloPay integration flow and requirements
     - VNPay integration flow and requirements
     - VietQR QR code generation specification
   - **Security Documentation**:
     - Authentication and authorization strategy
     - Webhook signature verification methods
     - Data encryption and PCI compliance considerations
   - **Testing Strategy Documentation**:
     - Test plan and test cases structure
     - Unit testing approach with table-driven tests
     - Integration testing strategy
     - Mock generation strategy
   - **API Documentation**:
     - OpenAPI/Swagger specification
     - Endpoint documentation with examples
     - Error code reference

1. **Project Setup & Infrastructure**

   - Initialize Go 1.25+ module
   - Set up dependencies (gin, postgres, stripe, paypal, zalopay utils, vnpay, viper, logrus, datadog, gomock, testify, etc.)
   - Create directory structure (internal/, pkg/, cmd/, config/, migrations/)
   - Set up Makefile for mock generation and testing
   - Create Docker and docker-compose.yml files

2. **Shared Utilities (pkg/)**

   - Write tests for logger wrapper (logrus + datadog)
   - Implement logger with structured logging
   - Write tests for tracer wrapper (datadog APM)
   - Implement tracer with context propagation
   - Write tests for metrics wrapper (datadog statsd)
   - Implement metrics collection
   - Write tests for custom validators
   - Implement validation utilities
   - Write tests for error types
   - Implement common error types and handlers

3. **Configuration Management**

   - Write tests for config loader
   - Implement Viper-based config loading (YAML + env variables)
   - Create base config.yaml and environment-specific configs (dev, sit, uat, nft, stg, prd)
   - Add .env.example with all configuration options
   - Implement config validation with struct tags

4. **Domain Layer (TDD)**

   - Write tests for domain entities (Payment, Refund, Transaction)
   - Implement entities with validation and business logic
   - Define repository interfaces (PaymentRepository, RefundRepository)
   - Define PaymentProvider interface (Charge, Refund, VerifyWebhook, GetStatus, GenerateQR)
   - Define domain errors
   - Generate mocks for all interfaces

5. **Infrastructure - Database (TDD)**

   - Set up PostgreSQL connection with health checks
   - Write SQL migrations (payments, refunds, transactions tables)
   - Write tests for payment repository (using test database)
   - Implement payment repository with table-driven tests
   - Write tests for refund repository
   - Implement refund repository with full coverage
   - Create cmd/migrate entry point for migrations

6. **Infrastructure - Payment Providers (TDD)**

   - **Stripe**: Write tests, implement provider (Charge, Refund, Webhook verification)
   - **PayPal**: Write tests, implement provider (Charge, Refund, Webhook verification)
   - **ZaloPay**: Write tests for MAC signature, implement provider (Order creation, Callback handling, Refund, Status query)
   - **VNPay**: Write tests for HMAC SHA256, implement provider (Payment URL generation, IPN handling, Refund, Transaction query)
   - **Mock Provider**: Write tests, implement in-memory provider for testing
   - **VietQR**: Write tests, implement QR code generation service
   - Write tests for provider factory, implement factory with strategy pattern

7. **Application Layer - Use Cases (TDD)**

   - Write tests for payment use cases (create, process, get, list) using mocked repositories and providers
   - Implement payment service with business logic
   - Write tests for refund use cases (create, process, get)
   - Implement refund service
   - Write tests for webhook use cases (validate, process) per provider
   - Implement webhook service with signature verification
   - Write tests for QR code generation use case
   - Implement QR code service integration

8. **Interface Layer - HTTP API (TDD)**

   - Write tests for payment handlers using httptest and mocked services
   - Implement payment handlers (POST /payments, GET /payments/:id, GET /payments)
   - Write tests for refund handlers
   - Implement refund handlers (POST /refunds, GET /refunds/:id)
   - Write tests for webhook handlers (per provider)
   - Implement webhook handlers (POST /webhooks/stripe, /webhooks/paypal, /webhooks/zalopay, /webhooks/vnpay)
   - Write tests for middleware (rate limit, timeout, error handler, logging)
   - Implement production-ready middleware
   - Implement health check endpoints (/health, /ready)
   - Implement metrics endpoint
   - Set up Gin router with all routes

9. **Server & DI Setup**

   - Implement cmd/server/main.go with dependency injection
   - Wire all layers together
   - Implement graceful shutdown (SIGTERM/SIGINT handling)
   - Configure server timeouts (read, write, idle)
   - Configure max request body size
   - Set up request ID propagation
   - Initialize Datadog tracer and metrics

10. **Docker & Deployment**

    - Create multi-stage Dockerfile (builder + runtime)
    - Configure docker-compose.yml (app, postgres, datadog-agent)
    - Set up environment-specific docker-compose overrides
    - Configure health checks for all services
    - Set up persistent volumes for database

11. **Documentation & Testing**

    - Run full test suite and achieve 100% coverage
    - Generate test coverage report
    - Write comprehensive README with API documentation
    - Document all environment variables
    - Create setup and deployment guide
    - Document provider-specific integration details
    - Add API endpoint examples with curl commands

## Go 1.25+ Features & Best Practices

**Language Features:**

- **Generics**: Use generics for type-safe repository interfaces and response wrappers
- **Error Handling**: Use standard error wrapping with `fmt.Errorf("%w")` and `errors.Join()`
- **Context Propagation**: Proper context usage throughout the application for cancellation and timeouts
- **Structured Logging**: Use structured logging with context values

**Performance Optimizations:**

- **DWARF v5 Debug Info**: Smaller binary sizes and faster linking
- **Improved Slice Allocation**: Stack allocation for small slices reduces heap pressure
- **Enhanced Runtime**: Better performance in containerized environments
- **Compiler Optimizations**: Take advantage of loop optimizations and inlining improvements

**Best Practices:**

- **Go Modules**: Use Go workspaces for multi-module projects if needed
- **Zero-Value Useful**: Design structs with useful zero values
- **Interface Segregation**: Small, focused interfaces in domain layer
- **Dependency Injection**: Constructor functions returning interfaces
- **Context-First**: Always pass context as first parameter in functions
- **Error Wrapping**: Preserve error context through the stack
- **Concurrent-Safe**: Use sync package primitives properly, avoid shared mutable state
- **Resource Cleanup**: Use `defer` for cleanup, implement io.Closer where appropriate

**Security:**

- **Input Validation**: Validate all inputs at the interface layer
- **SQL Injection Prevention**: Use parameterized queries
- **Secrets Management**: Never hardcode secrets, use environment variables
- **TLS/HTTPS**: Enforce HTTPS in production
- **Webhook Signature Verification**: Always verify webhook signatures

**Code Organization:**

- **Flat Package Structure**: Avoid deep nesting within packages
- **Internal Package**: Use `internal/` to prevent external imports
- **Package-Level Docs**: Document all exported types and functions
- **go:generate Directives**: Use for mock generation and code generation

## Key Design Decisions

- **Provider Switching**: Use factory pattern + configuration to select provider at runtime
- **Idempotency**: Use idempotency keys for payment operations
- **Webhook Security**: Verify webhook signatures per provider specifications
- **Error Handling**: Domain-specific errors with proper HTTP status mapping
- **Transaction Safety**: Use database transactions for critical operations
- **Graceful Degradation**: Circuit breaker pattern for external provider calls
- **Observability**: Distributed tracing with Datadog, structured logging with correlation IDs

### To-dos

- [x] Write comprehensive SDLC documentation at `docs/` (24 files with Mermaid diagrams)
- [x] Initialize Go module with all dependencies (go.mod, go.sum created)
- [ ] Create configuration files (config.yaml, .env.example) with Viper setup
- [ ] Implement shared utilities in pkg/ (logger, tracer, metrics, validator, errors)
- [ ] Create domain entities, interfaces, and value objects with tests (TDD)
- [ ] Set up PostgreSQL connection, migrations, and repository implementations
- [ ] Implement all payment providers (Stripe, PayPal, ZaloPay, VNPay, Mock) with factory
- [ ] Implement payment, refund, and webhook use cases with full test coverage
- [ ] Create Gin REST API handlers, middleware, and routing
- [ ] Set up server entry point with dependency injection and graceful shutdown
- [ ] Create Dockerfile, docker-compose.yml, and migration entry point
- [ ] Run full test suite and achieve 80%+ code coverage