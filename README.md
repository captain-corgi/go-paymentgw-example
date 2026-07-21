# Payment Gateway - Clean Architecture

A production-ready payment gateway built with Go, following Clean Architecture principles and supporting multiple payment providers.

## Features

- **Multi-Provider Support**: Stripe, PayPal, ZaloPay, VNPay, and Mock provider
- **Clean Architecture**: Clear separation of concerns with Domain, Application, Infrastructure, and Interface layers
- **Test-Driven Development**: Comprehensive unit tests with table-driven testing and mocks
- **Production-Ready**: Graceful shutdown, rate limiting, request timeouts, health checks
- **Observability**: Datadog APM integration for monitoring and tracing
- **Docker Support**: Fully containerized with Docker Compose
- **Database Migrations**: Versioned PostgreSQL migrations
- **Webhook Support**: Secure webhook handling with signature verification
- **QR Code Generation**: VietQR support for bank transfers

## Architecture

```
├── cmd/                    # Application entry points
│   ├── server/            # HTTP server
│   └── migrate/           # Database migrations
├── pkg/                   # Shared utilities
│   ├── logger/           # Logging wrapper
│   ├── tracer/           # Datadog APM tracer
│   ├── metrics/          # Metrics collection
│   ├── validator/        # Input validation
│   └── errors/           # Error handling
├── internal/              # Private application code
│   ├── domain/           # Business entities and interfaces
│   ├── application/      # Use cases and business logic
│   ├── infrastructure/   # External integrations
│   └── interface/        # HTTP handlers and DTOs
├── config/                # Configuration files
├── migrations/            # SQL migration files
└── docs/                  # Documentation
```

## Quick Start

### Prerequisites

- Go 1.23+
- Docker & Docker Compose
- PostgreSQL 15+ (or use Docker)
- Make (optional, for convenience)

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/your-org/go-paymentgw-example.git
   cd go-paymentgw-example
   ```

2. **Set up environment variables**
   ```bash
   cp .env.example .env
   # Edit .env with your configuration
   ```

3. **Start with Docker Compose**
   ```bash
   docker-compose up -d
   ```

4. **Or run locally**
   ```bash
   # Install dependencies
   go mod download

   # Run migrations
   make migrate-up

   # Start server
   make run
   ```

The API will be available at `http://localhost:8080`

## Configuration

Configuration is managed through:
1. YAML files (`config/config.yaml`, `config/config.{env}.yaml`)
2. Environment variables (highest priority)
3. `.env` file

Set the `ENV` variable to switch environments:
- `dev` - Development
- `sit` - System Integration Test
- `uat` - User Acceptance Test
- `nft` - Non-Functional Test
- `stg` - Staging
- `prd` - Production

## API Endpoints

### Payments

- `POST /api/v1/payments` - Create a payment
- `GET /api/v1/payments/:id` - Get payment details
- `GET /api/v1/payments` - List payments

### Refunds

- `POST /api/v1/refunds` - Create a refund
- `GET /api/v1/refunds/:id` - Get refund details

### Webhooks

- `POST /api/v1/webhooks/stripe` - Stripe webhooks
- `POST /api/v1/webhooks/paypal` - PayPal webhooks
- `POST /api/v1/webhooks/zalopay` - ZaloPay callbacks
- `GET /api/v1/webhooks/vnpay` - VNPay IPN

### Health & Monitoring

- `GET /health` - Basic health check
- `GET /ready` - Readiness check
- `GET /metrics` - Prometheus metrics

See [API Documentation](docs/api/api-endpoints.md) for detailed information.

## Development

### Running Tests

```bash
# Run all tests
make test

# Run unit tests only
make test-unit

# Run integration tests
make test-integration

# Generate coverage report
make coverage
```

### Generate Mocks

```bash
make mocks
```

Mocks are generated using `go.uber.org/mock` and placed in `mocks/` subdirectories.

### Code Formatting

```bash
make fmt
```

### Linting

```bash
make lint
```

## Testing

The project follows Test-Driven Development with:
- **Table-driven tests** for comprehensive coverage
- **Mocked dependencies** using gomock
- **Integration tests** with test database
- **100% coverage goal** for business logic

Example test structure:
```go
func TestPaymentService_CreatePayment(t *testing.T) {
    tests := []struct {
        name    string
        input   CreatePaymentInput
        want    *Payment
        wantErr bool
    }{
        // Test cases...
    }
    
    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            // Test implementation
        })
    }
}
```

## Payment Providers

### Stripe (International)

```go
providers:
  stripe:
    api_key: "sk_test_..."
    webhook_secret: "whsec_..."
```

### PayPal (International)

```go
providers:
  paypal:
    client_id: "..."
    client_secret: "..."
    mode: "sandbox"
```

### ZaloPay (Vietnam)

```go
providers:
  zalopay:
    app_id: "..."
    key1: "..."
    key2: "..."
```

### VNPay (Vietnam)

```go
providers:
  vnpay:
    tmn_code: "..."
    hash_secret: "..."
```

See [Provider Integration Guides](docs/providers/) for detailed setup.

## Docker Deployment

### Build and Run

```bash
# Build images
make docker-build

# Start services
make docker-up

# View logs
make docker-logs

# Stop services
make docker-down
```

### Services

- **app**: Payment Gateway API (port 8080)
- **postgres**: PostgreSQL database (port 5432)
- **datadog-agent**: Datadog monitoring agent
- **migrate**: Database migration (runs once)

## Database Migrations

Migrations are managed using `golang-migrate/migrate`.

```bash
# Run migrations
make migrate-up

# Rollback last migration
make migrate-down

# Create new migration
migrate create -ext sql -dir migrations -seq migration_name
```

## Monitoring & Observability

### Datadog Integration

- **APM Tracing**: Distributed tracing for all requests
- **Metrics**: Custom metrics for business KPIs
- **Logging**: Structured logs with correlation IDs

Configure Datadog:
```env
DATADOG_ENABLED=true
DATADOG_AGENT_HOST=datadog-agent
DD_API_KEY=<datadog_api_key>
```

### Health Checks

```bash
# Application health
curl http://localhost:8080/health

# Readiness check
curl http://localhost:8080/ready

# Metrics (Prometheus format)
curl http://localhost:8080/metrics
```

## Security

- **Webhook Verification**: All webhooks verified with provider signatures
- **Rate Limiting**: Configurable rate limits per IP/user
- **Input Validation**: Comprehensive request validation
- **SQL Injection Prevention**: Parameterized queries
- **TLS/HTTPS**: Enforced in production
- **Secrets Management**: Environment-based configuration

## Documentation

- [Functional Requirements](docs/requirements/functional-requirements.md)
- [Architecture Overview](docs/architecture/system-architecture.md)
- [Clean Architecture](docs/architecture/clean-architecture.md)
- [Database Schema](docs/architecture/database-erd.md)
- [API Reference](docs/api/api-endpoints.md)
- [Testing Strategy](docs/testing/test-strategy.md)
- [Deployment Guide](docs/deployment/docker-compose-setup.md)

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for your changes
4. Ensure all tests pass
5. Submit a pull request

## License

[MIT License](LICENSE)

## Support

For questions or issues, please open an issue on GitHub or contact the team.

---

**Built with ❤️ using Go and Clean Architecture principles**
