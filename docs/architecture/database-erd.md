# Database Entity Relationship Diagram

## Database Overview

The Payment Gateway uses PostgreSQL as the primary database with a normalized schema supporting payments, refunds, transactions, and audit trails.

## Entity Relationship Diagram

```mermaid
erDiagram
    PAYMENTS ||--o{ REFUNDS : "has"
    PAYMENTS ||--o{ TRANSACTIONS : "contains"
    PAYMENTS }o--|| CUSTOMERS : "belongs to"
    REFUNDS ||--o{ TRANSACTIONS : "contains"

    PAYMENTS {
        uuid id PK
        string payment_id UK "Unique payment identifier"
        uuid customer_id FK
        string provider_type "stripe, paypal, zalopay, vnpay, mock"
        string provider_transaction_id "Provider's transaction ID"
        decimal amount "Payment amount"
        string currency "Currency code (USD, VND, etc)"
        string status "pending, processing, succeeded, failed, cancelled"
        string payment_method "card, bank_transfer, wallet, qr_code"
        jsonb metadata "Additional payment data"
        string idempotency_key UK "For duplicate prevention"
        timestamp idempotency_expires_at "Expiration time for idempotency"
        string payment_url "Redirect URL for payment"
        string error_code "Error code if failed"
        string error_message "Error message if failed"
        timestamp created_at
        timestamp updated_at
        timestamp processed_at
        timestamp expires_at
    }

    REFUNDS {
        uuid id PK
        string refund_id UK "Unique refund identifier"
        uuid payment_id FK
        string provider_refund_id "Provider's refund ID"
        decimal amount "Refund amount"
        string currency "Currency code"
        string status "pending, processing, succeeded, failed"
        string reason "Reason for refund"
        jsonb metadata "Additional refund data"
        string error_code "Error code if failed"
        string error_message "Error message if failed"
        timestamp created_at
        timestamp updated_at
        timestamp processed_at
    }

    CUSTOMERS {
        uuid id PK
        string customer_id UK "Unique customer identifier"
        string email "Customer email"
        string name "Customer name"
        string phone "Customer phone"
        jsonb metadata "Additional customer data"
        timestamp created_at
        timestamp updated_at
    }

    TRANSACTIONS {
        uuid id PK
        string transaction_id UK "Unique transaction identifier"
        uuid payment_id FK "Reference to payment"
        uuid refund_id FK "Reference to refund (nullable)"
        string transaction_type "payment, refund, reversal"
        string event_type "created, processing, succeeded, failed, webhook_received"
        string provider_type "Provider name"
        string provider_event_id "Provider's event/webhook ID"
        string status "Current status"
        jsonb request_metadata "Sanitized request metadata"
        jsonb response_metadata "Sanitized response metadata"
        string correlation_id "For distributed tracing"
        timestamp created_at
    }

    IDEMPOTENCY_KEYS {
        string key PK "Idempotency key"
        string resource_type "payment, refund"
        uuid resource_id "ID of created resource"
        integer status_code "HTTP status code"
        jsonb response_body "Cached response"
        timestamp expires_at "Key expiration"
        timestamp created_at
    }

    WEBHOOK_EVENTS {
        uuid id PK
        string event_id UK "Provider's event ID"
        string provider_type "stripe, paypal, zalopay, vnpay"
        string event_type "payment.succeeded, refund.processed, etc"
        string payload_digest "SHA-256 digest of webhook payload"
        string signature_digest "SHA-256 digest of webhook signature"
        boolean verified "Signature verification result"
        boolean processed "Processing status"
        string processing_error "Error if processing failed"
        uuid payment_id FK "Associated payment (nullable)"
        uuid refund_id FK "Associated refund (nullable)"
        timestamp received_at
        timestamp processed_at
        timestamp created_at
    }

    WEBHOOK_EVENTS }o--o| PAYMENTS : "references"
    WEBHOOK_EVENTS }o--o| REFUNDS : "references"
```

## Table Descriptions

### Payments Table

Stores all payment transactions across providers.

```sql
CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_id VARCHAR(255) UNIQUE NOT NULL,
    customer_id UUID REFERENCES customers(id),
    provider_type VARCHAR(50) NOT NULL,
    provider_transaction_id VARCHAR(255),
    amount DECIMAL(19, 4) NOT NULL CHECK (amount > 0),
    currency VARCHAR(3) NOT NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'pending',
    payment_method VARCHAR(50),
    metadata JSONB DEFAULT '{}',
    idempotency_key VARCHAR(255) UNIQUE,
    idempotency_expires_at TIMESTAMP,
    payment_url TEXT,
    error_code VARCHAR(100),
    error_message TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP,
    expires_at TIMESTAMP
);

-- Indexes
CREATE INDEX idx_payments_customer_id ON payments(customer_id);
CREATE INDEX idx_payments_provider_type ON payments(provider_type);
CREATE INDEX idx_payments_status ON payments(status);
CREATE INDEX idx_payments_created_at ON payments(created_at);
CREATE INDEX idx_payments_provider_transaction_id ON payments(provider_transaction_id);
CREATE INDEX idx_payments_idempotency_key ON payments(idempotency_key) WHERE idempotency_key IS NOT NULL;
```

**Constraints:**
- Payment amount must be positive
- Status must be one of: pending, processing, succeeded, failed, cancelled
- Provider type must be one of: stripe, paypal, zalopay, vnpay, mock

### Refunds Table

Stores all refund transactions.

```sql
CREATE TABLE refunds (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    refund_id VARCHAR(255) UNIQUE NOT NULL,
    payment_id UUID NOT NULL REFERENCES payments(id),
    provider_refund_id VARCHAR(255),
    amount DECIMAL(19, 4) NOT NULL CHECK (amount > 0),
    currency VARCHAR(3) NOT NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'pending',
    reason TEXT,
    metadata JSONB DEFAULT '{}',
    error_code VARCHAR(100),
    error_message TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP
);

-- Indexes
CREATE INDEX idx_refunds_payment_id ON refunds(payment_id);
CREATE INDEX idx_refunds_status ON refunds(status);
CREATE INDEX idx_refunds_created_at ON refunds(created_at);
CREATE INDEX idx_refunds_provider_refund_id ON refunds(provider_refund_id);

-- Constraint: Refund amount cannot exceed payment amount
ALTER TABLE refunds ADD CONSTRAINT check_refund_amount
CHECK (
    amount <= (SELECT amount FROM payments WHERE id = payment_id)
);
```

**Constraints:**
- Refund amount must be positive
- Refund amount cannot exceed original payment amount
- Status must be one of: pending, processing, succeeded, failed

### Customers Table

Stores customer information.

```sql
CREATE TABLE customers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_id VARCHAR(255) UNIQUE NOT NULL,
    email VARCHAR(255),
    name VARCHAR(255),
    phone VARCHAR(50),
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX idx_customers_email ON customers(email);
CREATE INDEX idx_customers_customer_id ON customers(customer_id);
```

### Transactions Table

Audit trail for all payment-related events.

```sql
CREATE TABLE transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    transaction_id VARCHAR(255) UNIQUE NOT NULL,
    payment_id UUID REFERENCES payments(id),
    refund_id UUID REFERENCES refunds(id),
    transaction_type VARCHAR(50) NOT NULL,
    event_type VARCHAR(100) NOT NULL,
    provider_type VARCHAR(50),
    provider_event_id VARCHAR(255),
    status VARCHAR(50),
    request_metadata JSONB,
    response_metadata JSONB,
    correlation_id VARCHAR(255),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX idx_transactions_payment_id ON transactions(payment_id);
CREATE INDEX idx_transactions_refund_id ON transactions(refund_id);
CREATE INDEX idx_transactions_transaction_type ON transactions(transaction_type);
CREATE INDEX idx_transactions_created_at ON transactions(created_at);
CREATE INDEX idx_transactions_correlation_id ON transactions(correlation_id);
```

**Purpose:**
- Immutable audit trail
- Debugging and reconciliation
- Distributed tracing support
- Store only sanitized metadata, never provider credentials or full request/response bodies

### Idempotency Keys Table

Manages idempotency for API operations.

```sql
CREATE TABLE idempotency_keys (
    key VARCHAR(255) PRIMARY KEY,
    resource_type VARCHAR(50) NOT NULL,
    resource_id UUID NOT NULL,
    status_code INTEGER NOT NULL,
    response_body JSONB,
    expires_at TIMESTAMP NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX idx_idempotency_keys_expires_at ON idempotency_keys(expires_at);
CREATE INDEX idx_idempotency_keys_resource ON idempotency_keys(resource_type, resource_id);
```

**Purpose:**
- Prevent duplicate payments
- Return cached responses for duplicate requests
- Automatic expiration via TTL
- Cached responses must be sanitized before storage and must not include secrets, raw provider payloads, or cardholder data

### Webhook Events Table

Stores incoming webhook events from providers.

```sql
CREATE TABLE webhook_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id VARCHAR(255) UNIQUE NOT NULL,
    provider_type VARCHAR(50) NOT NULL,
    event_type VARCHAR(100) NOT NULL,
    payload_digest VARCHAR(64) NOT NULL,
    signature_digest VARCHAR(64),
    verified BOOLEAN DEFAULT FALSE,
    processed BOOLEAN DEFAULT FALSE,
    processing_error TEXT,
    payment_id UUID REFERENCES payments(id),
    refund_id UUID REFERENCES refunds(id),
    received_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX idx_webhook_events_provider_type ON webhook_events(provider_type);
CREATE INDEX idx_webhook_events_processed ON webhook_events(processed);
CREATE INDEX idx_webhook_events_payment_id ON webhook_events(payment_id);
CREATE INDEX idx_webhook_events_refund_id ON webhook_events(refund_id);
CREATE INDEX idx_webhook_events_received_at ON webhook_events(received_at);
```

**Purpose:**
- Idempotent webhook processing
- Webhook replay capability
- Debugging webhook issues
- Store payload and signature digests instead of full webhook bodies or signatures unless encrypted quarantine storage is explicitly required

## Database Schema Visualization

```mermaid
graph TB
    subgraph "Core Tables"
        Payments[PAYMENTS<br/>Payment transactions]
        Refunds[REFUNDS<br/>Refund transactions]
        Customers[CUSTOMERS<br/>Customer info]
    end
    
    subgraph "Audit & Support Tables"
        Transactions[TRANSACTIONS<br/>Audit trail]
        Idempotency[IDEMPOTENCY_KEYS<br/>Duplicate prevention]
        Webhooks[WEBHOOK_EVENTS<br/>Provider events]
    end
    
    Payments -->|1:N| Refunds
    Customers -->|1:N| Payments
    Payments -->|1:N| Transactions
    Refunds -->|1:N| Transactions
    Payments -->|1:N| Webhooks
    Refunds -->|1:N| Webhooks

    style Payments fill:#4caf50
    style Refunds fill:#2196f3
    style Customers fill:#ff9800
    style Transactions fill:#9c27b0
    style Idempotency fill:#f44336
    style Webhooks fill:#00bcd4
```

## Data Types & Conventions

### Primary Keys
- All tables use UUID as primary key
- Generated using `gen_random_uuid()` (PostgreSQL 13+)

### Timestamps
- All timestamps use `TIMESTAMP WITHOUT TIME ZONE`
- Stored in UTC
- Application handles timezone conversion

### Monetary Values
- Use `DECIMAL(19, 4)` for precision
- 19 total digits, 4 decimal places
- Supports up to 999,999,999,999,999.9999

### JSON Fields
- Use `JSONB` for structured data
- Better performance than JSON
- Supports indexing with GIN indexes

### Status Enums
Implemented as VARCHAR with CHECK constraints:
- Easier to modify than native ENUMs
- Application-level validation

## Indexing Strategy

### Query Patterns

```mermaid
graph LR
    subgraph "Read Patterns"
        GetByID[Get payment by ID]
        ListByCustomer[List payments by customer]
        ListByStatus[List payments by status]
        ListByDate[List payments by date range]
        GetByProvider[Get by provider transaction ID]
    end
    
    subgraph "Indexes"
        PK[Primary Key: id]
        UK_PaymentID[Unique: payment_id]
        IDX_Customer[Index: customer_id]
        IDX_Status[Index: status]
        IDX_Created[Index: created_at]
        IDX_Provider[Index: provider_transaction_id]
    end
    
    GetByID --> PK
    GetByID --> UK_PaymentID
    ListByCustomer --> IDX_Customer
    ListByStatus --> IDX_Status
    ListByDate --> IDX_Created
    GetByProvider --> IDX_Provider
```

### Composite Indexes

For common query patterns:

```sql
-- Payments by customer and status
CREATE INDEX idx_payments_customer_status ON payments(customer_id, status);

-- Payments by date range and status  
CREATE INDEX idx_payments_date_status ON payments(created_at DESC, status);

-- Refunds by payment and status
CREATE INDEX idx_refunds_payment_status ON refunds(payment_id, status);
```

## Data Partitioning Strategy

For large-scale deployments, consider partitioning by date:

```sql
-- Partition payments by month
CREATE TABLE payments_2024_01 PARTITION OF payments
    FOR VALUES FROM ('2024-01-01') TO ('2024-02-01');

CREATE TABLE payments_2024_02 PARTITION OF payments
    FOR VALUES FROM ('2024-02-01') TO ('2024-03-01');
```

## Backup & Recovery

### Backup Strategy
- Daily full backups
- Continuous WAL archiving
- Point-in-time recovery (PITR) capability
- 30-day retention period

### Recovery Objectives
- **RTO** (Recovery Time Objective): < 1 hour
- **RPO** (Recovery Point Objective): < 5 minutes

## Data Retention Policy

| Table            | Retention Period | Archive Strategy                   |
| ---------------- | ---------------- | ---------------------------------- |
| Payments         | 7 years          | Move to cold storage after 2 years |
| Refunds          | 7 years          | Move to cold storage after 2 years |
| Transactions     | 7 years          | Partition by year                  |
| Webhook Events   | 90 days          | Delete after 90 days               |
| Idempotency Keys | 24 hours         | Auto-delete expired keys           |

## Performance Considerations

### Connection Pooling
```yaml
max_connections: 25
min_idle_connections: 10
max_connection_lifetime: 1h
connection_timeout: 30s
```

### Query Optimization
- Use prepared statements
- Avoid N+1 queries
- Use EXPLAIN ANALYZE for slow queries
- Monitor query performance with pg_stat_statements

### Vacuum & Analyze
```sql
-- Auto vacuum configuration
autovacuum = on
autovacuum_naptime = 1min
autovacuum_vacuum_scale_factor = 0.1
autovacuum_analyze_scale_factor = 0.05
```

## Migration Strategy

### Migration Tool
Using `golang-migrate/migrate`:

```bash
# Create migration
migrate create -ext sql -dir migrations -seq create_payments_table

# Apply migrations
migrate -path migrations -database "postgres://..." up

# Rollback
migrate -path migrations -database "postgres://..." down 1
```

### Migration Best Practices
- Migrations are immutable
- Test migrations on staging first
- Backup before production migration
- Use transactions when possible
- Plan for zero-downtime migrations
