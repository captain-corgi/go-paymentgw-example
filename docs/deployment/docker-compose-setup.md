# Docker Compose Setup

## Overview

The Payment Gateway runs in Docker containers orchestrated by Docker Compose for consistent local development and deployment.

## Architecture

```mermaid
graph TB
    subgraph "Docker Compose"
        App[App Container<br/>Payment Gateway API]
        DB[(PostgreSQL Container<br/>Database)]
        DD[Datadog Agent Container<br/>Monitoring]
        Migrate[Migration Container<br/>One-time execution]
    end
    
    App -->|TCP 5432| DB
    App -->|UDP 8125| DD
    Migrate -->|TCP 5432| DB
    DD -->|HTTPS| Internet[Datadog Cloud]
    Client[External Clients] -->|HTTP 8080| App
    
    style App fill:#4caf50
    style DB fill:#2196f3
    style DD fill:#ff9800
```

## docker-compose.yml

```yaml
version: '3.8'

services:
  app:
    build:
      context: .
      dockerfile: Dockerfile
      target: runtime
    container_name: payment-gateway-api
    ports:
      - "8080:8080"
    environment:
      - ENV=${ENV:-dev}
      - DB_HOST=postgres
      - DB_PORT=5432
      - DB_USER=${DB_USER:-paymentgw}
      - DB_PASSWORD=${DB_PASSWORD:?DB_PASSWORD is required}
      - DB_NAME=${DB_NAME:-paymentgw}
      - DATADOG_ENABLED=${DATADOG_ENABLED:-true}
      - DATADOG_AGENT_HOST=datadog-agent
      - DB_SSL_MODE=${DB_SSL_MODE:-disable}
    depends_on:
      postgres:
        condition: service_healthy
      migrate:
        condition: service_completed_successfully
    networks:
      - app-network
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "wget", "--no-verbose", "--tries=1", "--spider", "http://localhost:8080/health"]
      interval: 10s
      timeout: 5s
      retries: 3
      start_period: 40s

  postgres:
    image: postgres:15-alpine
    container_name: payment-gateway-db
    environment:
      - POSTGRES_USER=${DB_USER:-paymentgw}
      - POSTGRES_PASSWORD=${DB_PASSWORD:?DB_PASSWORD is required}
      - POSTGRES_DB=${DB_NAME:-paymentgw}
    ports:
      - "127.0.0.1:5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
    networks:
      - app-network
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${DB_USER:-paymentgw}"]
      interval: 10s
      timeout: 5s
      retries: 5

  migrate:
    build:
      context: .
      dockerfile: Dockerfile
      target: runtime
    container_name: payment-gateway-migrate
    command: ["/app/migrate", "up"]
    environment:
      - DB_HOST=postgres
      - DB_PORT=5432
      - DB_USER=${DB_USER:-paymentgw}
      - DB_PASSWORD=${DB_PASSWORD:?DB_PASSWORD is required}
      - DB_NAME=${DB_NAME:-paymentgw}
      - DB_SSL_MODE=${DB_SSL_MODE:-disable}
    depends_on:
      postgres:
        condition: service_healthy
    networks:
      - app-network
    restart: "no"

  datadog-agent:
    image: gcr.io/datadoghq/agent:7
    container_name: payment-gateway-datadog
    environment:
      - DD_API_KEY=${DD_API_KEY}
      - DD_SITE=${DD_SITE:-datadoghq.com}
      - DD_APM_ENABLED=true
      - DD_APM_NON_LOCAL_TRAFFIC=true
      - DD_DOGSTATSD_NON_LOCAL_TRAFFIC=true
      - DD_LOGS_ENABLED=true
      - DD_LOGS_CONFIG_CONTAINER_COLLECT_ALL=true
      - DD_CONTAINER_EXCLUDE="name:datadog-agent"
    ports:
      - "127.0.0.1:8126:8126" # APM
      - "127.0.0.1:8125:8125/udp" # DogStatsD
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
      - /proc/:/host/proc/:ro
      - /sys/fs/cgroup/:/host/sys/fs/cgroup:ro
    networks:
      - app-network
    restart: unless-stopped

networks:
  app-network:
    driver: bridge

volumes:
  postgres_data:
    driver: local
```

## Dockerfile

```dockerfile
# Build stage
FROM golang:1.23-alpine AS builder

WORKDIR /build

# Install dependencies
RUN apk add --no-cache git

# Copy go mod files
COPY go.mod go.sum ./
RUN go mod download

# Copy source code
COPY . .

# Build binaries
RUN CGO_ENABLED=0 GOOS=linux go build -a -installsuffix cgo -o server ./cmd/server
RUN CGO_ENABLED=0 GOOS=linux go build -a -installsuffix cgo -o migrate ./cmd/migrate

# Runtime stage
FROM alpine:3.21 AS runtime

RUN apk --no-cache add ca-certificates wget

WORKDIR /app

RUN addgroup -S app && adduser -S app -G app

# Copy binaries from builder
COPY --from=builder /build/server .
COPY --from=builder /build/migrate .

# Copy configuration files
COPY config/ ./config/
COPY migrations/ ./migrations/

# Expose port
EXPOSE 8080

USER app

# Run server by default
CMD ["/app/server"]
```

## Environment Configuration

### .env.example

```bash
# Environment
ENV=dev

# Database
DB_HOST=postgres
DB_PORT=5432
DB_USER=paymentgw
DB_PASSWORD=<generate-with-openssl-rand-base64-32>
DB_NAME=paymentgw
DB_SSL_MODE=disable
DB_MAX_CONNECTIONS=25
DB_MAX_IDLE_CONNECTIONS=10

# Server
SERVER_PORT=8080
SERVER_READ_TIMEOUT=30s
SERVER_WRITE_TIMEOUT=30s

# Payment Providers
# Stripe
STRIPE_API_KEY=sk_test_...
STRIPE_WEBHOOK_SECRET=whsec_...

# PayPal
PAYPAL_CLIENT_ID=...
PAYPAL_CLIENT_SECRET=...
PAYPAL_MODE=sandbox

# ZaloPay
ZALOPAY_APP_ID=...
ZALOPAY_KEY1=...
ZALOPAY_KEY2=...

# VNPay
VNPAY_TMN_CODE=...
VNPAY_HASH_SECRET=...

# Datadog
DATADOG_ENABLED=true
DATADOG_AGENT_HOST=datadog-agent
DATADOG_AGENT_PORT=8126
DD_API_KEY=<datadog_api_key>
DD_SITE=datadoghq.com

# Application
LOG_LEVEL=debug
IDEMPOTENCY_KEY_EXPIRATION=24h
```

## Usage

### Start Services

```bash
# Start all services
docker-compose up -d

# Start specific service
docker-compose up -d app

# View logs
docker-compose logs -f app

# View all logs
docker-compose logs -f
```

### Stop Services

```bash
# Stop all services
docker-compose down

# Stop and remove volumes
docker-compose down -v
```

### Rebuild Services

```bash
# Rebuild all
docker-compose build

# Rebuild specific service
docker-compose build app

# Rebuild and restart
docker-compose up -d --build
```

### Run Migrations

```bash
# Migrations run automatically on startup
# To run manually:
docker-compose run --rm migrate

# Rollback migration
docker-compose run --rm migrate down 1
```

### Database Access

```bash
# Connect to PostgreSQL
docker-compose exec postgres psql -U paymentgw -d paymentgw

# Backup database
docker-compose exec postgres pg_dump -U paymentgw paymentgw > backup.sql

# Restore database
docker-compose exec -T postgres psql -U paymentgw paymentgw < backup.sql
```

### View Container Status

```bash
# List running containers
docker-compose ps

# View resource usage
docker-compose stats

# Inspect container
docker-compose exec app sh
```

## Environment-Specific Overrides

### docker-compose.dev.yml

```yaml
version: '3.8'

services:
  app:
    environment:
      - LOG_LEVEL=debug
      - DATADOG_ENABLED=false
    ports:
      - "8080:8080"
      - "2345:2345" # Delve debugger
```

### docker-compose.prod.yml

```yaml
version: '3.8'

services:
  app:
    environment:
      - LOG_LEVEL=info
      - DATADOG_ENABLED=true
    deploy:
      replicas: 3
      resources:
        limits:
          cpus: '1'
          memory: 512M
```

### Usage with Overrides

```bash
# Development
docker-compose -f docker-compose.yml -f docker-compose.dev.yml up -d

# Production
docker-compose -f docker-compose.yml -f docker-compose.prod.yml up -d
```

## Health Checks

### Application Health

```bash
curl http://localhost:8080/health
```

### Database Health

```bash
docker-compose exec postgres pg_isready -U paymentgw
```

### Service Dependencies

```mermaid
graph LR
    Postgres[PostgreSQL] --> Migrate[Migration]
    Migrate --> App[Application]
    Postgres -.-> App
    DataDog[Datadog Agent] -.-> App
```

## Troubleshooting

### Common Issues

**Issue**: Container fails to start
```bash
# Check logs
docker-compose logs app

# Check container status
docker-compose ps
```

**Issue**: Database connection refused
```bash
# Verify PostgreSQL is running
docker-compose ps postgres

# Check PostgreSQL logs
docker-compose logs postgres

# Test connection
docker-compose exec postgres psql -U paymentgw -d paymentgw -c "SELECT 1;"
```

**Issue**: Port already in use
```bash
# Change port in docker-compose.yml or .env
ports:
  - "8081:8080"
```

## Best Practices

1. **Use .env files**: Never commit secrets to version control
2. **Health checks**: Define health checks for all services
3. **Resource limits**: Set CPU and memory limits in production
4. **Named volumes**: Use named volumes for data persistence
5. **Networks**: Use custom networks for service isolation
6. **Logging**: Configure log drivers for centralized logging
7. **Security**: Run containers as non-root user
8. **Restart policies**: Set appropriate restart policies
9. **Dependencies**: Use `depends_on` with health checks
10. **Cleanup**: Regularly prune unused images and volumes

```bash
# Cleanup
docker system prune -a
docker volume prune
```
