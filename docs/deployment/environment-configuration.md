# Environment Configuration Guide

## Overview

The Payment Gateway supports multiple deployment environments with environment-specific configuration management using Viper.

## Supported Environments

| Environment             | Code  | Purpose             | Stability     |
| ----------------------- | ----- | ------------------- | ------------- |
| Development             | `dev` | Local development   | Unstable      |
| System Integration Test | `sit` | Integration testing | Moderate      |
| User Acceptance Test    | `uat` | Business validation | Stable        |
| Non-Functional Test     | `nft` | Performance testing | Moderate      |
| Staging                 | `stg` | Pre-production      | Stable        |
| Production              | `prd` | Live environment    | Highly stable |

## Configuration Hierarchy

Configuration is loaded in the following order (later sources override earlier):

1. **Base Configuration** (`config/config.yaml`)
2. **Environment Configuration** (`config/config.{ENV}.yaml`)
3. **Environment Variables** (highest priority)

```mermaid
graph TD
    A[config.yaml] --> B[config.dev.yaml]
    B --> C[Environment Variables]
    C --> D[Final Configuration]
    
    style A fill:#e1f5fe
    style B fill:#fff3e0
    style C fill:#e8f5e9
    style D fill:#4caf50,color:#fff
```

## Switching Environments

Set the `ENV` environment variable:

```bash
# Development
export ENV=dev
./server

# Staging
export ENV=stg
./server

# Production
export ENV=prd
./server
```

## Configuration Files

### Base Configuration (`config/config.yaml`)

Common settings shared across all environments:

```yaml
app:
  name: "payment-gateway"
  version: "1.0.0"

server:
  read_timeout: 30s
  write_timeout: 30s
  idle_timeout: 60s
  max_body_size: 1048576

database:
  max_connections: 25
  max_idle_connections: 10
  connection_timeout: 30s

providers:
  timeout: 10s
```

### Development (`config/config.dev.yaml`)

```yaml
server:
  port: 8080
  environment: dev

database:
  host: localhost
  port: 5432
  database: paymentgw_dev
  ssl_mode: disable

logging:
  level: debug
  format: text

datadog:
  enabled: false

providers:
  active: mock  # Use mock provider
```

### System Integration Test (`config/config.sit.yaml`)

```yaml
server:
  port: 8080
  environment: sit

database:
  host: sit-db.internal
  port: 5432
  database: paymentgw_sit
  ssl_mode: require

logging:
  level: info
  format: json

datadog:
  enabled: true
  environment: sit

providers:
  active: vnpay
  vnpay:
    mode: sandbox
```

### User Acceptance Test (`config/config.uat.yaml`)

```yaml
server:
  port: 8080
  environment: uat

database:
  host: uat-db.internal
  port: 5432
  database: paymentgw_uat
  ssl_mode: require

logging:
  level: info
  format: json

datadog:
  enabled: true
  environment: uat

providers:
  active: vnpay
  vnpay:
    mode: sandbox
  stripe:
    mode: test
```

### Non-Functional Test (`config/config.nft.yaml`)

```yaml
server:
  port: 8080
  environment: nft

database:
  host: nft-db.internal
  port: 5432
  database: paymentgw_nft
  ssl_mode: require
  max_connections: 50  # Higher for load testing

logging:
  level: warn  # Less verbose for performance
  format: json

datadog:
  enabled: true
  environment: nft
  trace_sample_rate: 0.1  # Sample only 10%

providers:
  active: mock  # Use mock for performance testing
```

### Staging (`config/config.stg.yaml`)

```yaml
server:
  port: 8080
  environment: stg

database:
  host: stg-db.internal
  port: 5432
  database: paymentgw_stg
  ssl_mode: require

logging:
  level: info
  format: json

datadog:
  enabled: true
  environment: stg

providers:
  active: vnpay
  vnpay:
    mode: sandbox
  stripe:
    mode: test
  paypal:
    mode: sandbox
```

### Production (`config/config.prd.yaml`)

```yaml
server:
  port: 8080
  environment: prd

database:
  host: prd-db.internal
  port: 5432
  database: paymentgw_prd
  ssl_mode: require
  ssl_cert: /certs/postgresql.crt
  ssl_key: /certs/postgresql.key

logging:
  level: warn
  format: json

datadog:
  enabled: true
  environment: production
  trace_sample_rate: 1.0

providers:
  active: vnpay  # Or stripe, paypal based on region
  vnpay:
    mode: live
  stripe:
    mode: live
  paypal:
    mode: live
```

## Environment Variables

### Core Settings

```bash
# Environment
ENV=dev

# Server
SERVER_PORT=8080
SERVER_READ_TIMEOUT=30s
SERVER_WRITE_TIMEOUT=30s

# Database
DB_HOST=localhost
DB_PORT=5432
DB_USER=paymentgw
DB_PASSWORD=<generate-with-openssl-rand-base64-32>
DB_NAME=paymentgw
DB_SSL_MODE=disable
```

### Provider Credentials

```bash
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
```

### Datadog Configuration

```bash
DATADOG_ENABLED=true
DATADOG_AGENT_HOST=localhost
DATADOG_AGENT_PORT=8126
DD_SERVICE=payment-gateway
DD_ENV=dev
DD_VERSION=1.0.0
DD_API_KEY=<datadog_api_key>
```

## Environment Variable Naming

Use prefix `PAYMENTGW_` for all application variables:

```bash
PAYMENTGW_SERVER_PORT=8080
PAYMENTGW_LOG_LEVEL=info
```

Viper automatically maps these to nested config:
- `PAYMENTGW_SERVER_PORT` → `server.port`
- `PAYMENTGW_LOG_LEVEL` → `log.level`

## Secret Management

### Development
- Use `.env` file (not committed)
- Environment variables
- Generate unique local secrets with `openssl rand -base64 32`; do not reuse sample values.

### Production
- **AWS Secrets Manager**
- **HashiCorp Vault**
- **Kubernetes Secrets**
- Environment variables (injected at runtime)

```go
// Load secrets at startup
func LoadSecrets() error {
    if env := os.Getenv("ENV"); env == "prd" {
        return loadFromSecretsManager()
    }
    return loadFromEnvFile()
}
```

## Configuration Validation

Validate configuration on startup:

```go
type Config struct {
    Server   ServerConfig   `validate:"required"`
    Database DatabaseConfig `validate:"required"`
    Providers ProviderConfig `validate:"required"`
}

func ValidateConfig(cfg *Config) error {
    validate := validator.New()
    return validate.Struct(cfg)
}
```

## Environment-Specific Behavior

```go
func IsProduction() bool {
    return os.Getenv("ENV") == "prd"
}

func IsDevelopment() bool {
    return os.Getenv("ENV") == "dev"
}

// Example usage
if IsProduction() {
    // Enable strict validation
    // Use live payment providers
    // Enable all security features
} else {
    // Allow relaxed validation
    // Use sandbox/mock providers
    // Enable debug features
}
```

## Docker Compose Per Environment

### docker-compose.dev.yml

```yaml
version: '3.8'
services:
  app:
    environment:
      - ENV=dev
      - LOG_LEVEL=debug
      - DATADOG_ENABLED=false
    ports:
      - "8080:8080"
      - "2345:2345"  # Delve debugger
```

### docker-compose.prd.yml

```yaml
version: '3.8'
services:
  app:
    environment:
      - ENV=prd
      - LOG_LEVEL=warn
      - DATADOG_ENABLED=true
    deploy:
      replicas: 3
      resources:
        limits:
          cpus: '1'
          memory: 512M
```

## Usage

```bash
# Development
docker-compose up -d

# Staging
docker-compose -f docker-compose.yml -f docker-compose.stg.yml up -d

# Production
docker-compose -f docker-compose.yml -f docker-compose.prd.yml up -d
```

## Environment Checklist

### Development
- [ ] Local PostgreSQL running
- [ ] `.env` file configured
- [ ] Test API keys configured
- [ ] Debug logging enabled

### Staging
- [ ] Database accessible
- [ ] Datadog agent running
- [ ] SSL certificates valid
- [ ] Sandbox API keys configured
- [ ] Health checks passing

### Production
- [ ] All secrets in secrets manager
- [ ] SSL/TLS certificates valid
- [ ] Live API keys configured
- [ ] Monitoring configured
- [ ] Backups scheduled
- [ ] Scaling configured
- [ ] Rate limits configured
- [ ] Security scans passed

## Troubleshooting

### Config Not Loading

```bash
# Check environment variable
echo $ENV

# Verify config file exists
ls -la config/config.$ENV.yaml

# Test config loading
./server --validate-config
```

### Wrong Environment

```bash
# Verify loaded config
curl http://localhost:8080/health | jq .environment

# Check logs
docker logs payment-gateway-api | grep "environment"
```

### Database Connection Issues

```bash
# Test connection
psql -h $DB_HOST -U $DB_USER -d $DB_NAME

# Check SSL mode
echo $DB_SSL_MODE

# Verify certificates
openssl verify $DB_SSL_CERT
```

## Best Practices

1. **Never commit secrets** to version control
2. **Use environment variables** for secrets in production
3. **Validate configuration** on startup
4. **Document all settings** in `.env.example`
5. **Use different databases** per environment
6. **Enable SSL** in non-dev environments
7. **Sample logs differently** per environment
8. **Set appropriate timeouts** per environment
9. **Configure proper resource limits** per environment
10. **Test configuration** before deploying

## Resources

- [12-Factor App Configuration](https://12factor.net/config)
- [Viper Documentation](https://github.com/spf13/viper)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
