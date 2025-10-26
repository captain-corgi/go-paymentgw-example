# Functional Requirements

## 1. Payment Processing

### 1.1 Create Payment
- **ID**: FR-001
- **Description**: System must allow creating payment transactions with multiple payment providers
- **Actors**: Client Application, Payment Gateway API
- **Preconditions**: Valid API credentials and payment provider configuration
- **Input**: 
  - Payment amount
  - Currency
  - Customer information
  - Payment method
  - Provider type (Stripe, PayPal, ZaloPay, VNPay, Mock)
  - Idempotency key (optional)
- **Output**: 
  - Payment ID
  - Payment status
  - Provider transaction ID
  - Payment URL (for redirect-based flows)
- **Business Rules**:
  - Amount must be positive
  - Currency must be supported by the selected provider
  - Idempotency key prevents duplicate payments
  - Payment expires after configured timeout

### 1.2 Process Payment
- **ID**: FR-002
- **Description**: System must process payment through the selected provider
- **Actors**: Payment Gateway API, Payment Provider
- **Preconditions**: Valid payment created
- **Input**: Payment ID
- **Output**: Updated payment status (success, failed, pending)
- **Business Rules**:
  - Payment can only be processed once
  - Failed payments can be retried
  - Provider response must be validated

### 1.3 Get Payment Status
- **ID**: FR-003
- **Description**: System must retrieve payment status and details
- **Actors**: Client Application
- **Input**: Payment ID
- **Output**: 
  - Payment details
  - Current status
  - Transaction history
  - Provider information
- **Business Rules**:
  - Only authorized users can view payment details
  - Payment history is immutable

### 1.4 List Payments
- **ID**: FR-004
- **Description**: System must list payments with filtering and pagination
- **Actors**: Client Application
- **Input**: 
  - Filters (status, date range, provider, customer)
  - Pagination parameters (page, limit)
- **Output**: Paginated list of payments
- **Business Rules**:
  - Default pagination limit: 20 items
  - Maximum limit: 100 items

## 2. Refund Processing

### 2.1 Create Refund
- **ID**: FR-005
- **Description**: System must allow creating refunds for completed payments
- **Actors**: Client Application, Payment Gateway API
- **Preconditions**: Payment completed successfully
- **Input**:
  - Payment ID
  - Refund amount
  - Reason
- **Output**:
  - Refund ID
  - Refund status
  - Provider refund ID
- **Business Rules**:
  - Refund amount cannot exceed payment amount
  - Partial refunds are supported
  - Multiple refunds can be created until full amount is refunded
  - Refund must be initiated within provider time limits

### 2.2 Process Refund
- **ID**: FR-006
- **Description**: System must process refund through payment provider
- **Actors**: Payment Gateway API, Payment Provider
- **Input**: Refund ID
- **Output**: Updated refund status
- **Business Rules**:
  - Refund processing is asynchronous
  - Failed refunds can be retried

### 2.3 Get Refund Status
- **ID**: FR-007
- **Description**: System must retrieve refund status and details
- **Input**: Refund ID
- **Output**: Refund details and status
- **Business Rules**:
  - Refund history is tracked

## 3. Webhook Processing

### 3.1 Receive Webhooks
- **ID**: FR-008
- **Description**: System must receive and validate webhooks from payment providers
- **Actors**: Payment Provider, Payment Gateway API
- **Preconditions**: Webhook endpoints configured
- **Input**: 
  - Webhook payload
  - Provider signature
- **Output**: HTTP 200 OK or error response
- **Business Rules**:
  - Signature must be validated before processing
  - Duplicate webhooks are ignored (idempotency)
  - Invalid signatures are rejected

### 3.2 Process Provider Events
- **ID**: FR-009
- **Description**: System must process provider events and update payment status
- **Supported Events**:
  - Payment succeeded
  - Payment failed
  - Payment refunded
  - Payment disputed
- **Business Rules**:
  - Events update payment/refund status atomically
  - Event processing is idempotent

## 4. QR Code Generation

### 4.1 Generate VietQR Code
- **ID**: FR-010
- **Description**: System must generate VietQR-compliant QR codes for bank transfers
- **Actors**: Client Application
- **Input**:
  - Bank code
  - Account number
  - Amount
  - Description
- **Output**: 
  - QR code image (PNG)
  - QR code data string
- **Business Rules**:
  - QR code follows VietQR specification
  - Supports VNPay and ZaloPay integration

## 5. Provider Management

### 5.1 Switch Payment Provider
- **ID**: FR-011
- **Description**: System must support switching between payment providers
- **Supported Providers**:
  - Stripe (International)
  - PayPal (International)
  - ZaloPay (Vietnam)
  - VNPay (Vietnam)
  - Mock (Testing)
- **Business Rules**:
  - Provider selection based on configuration
  - Each provider implements common interface
  - Provider credentials validated on startup

## 6. System Health

### 6.1 Health Check
- **ID**: FR-012
- **Description**: System must provide health check endpoints
- **Endpoints**:
  - `/health` - Basic health check
  - `/ready` - Readiness check (database, providers)
  - `/metrics` - Metrics endpoint
- **Output**: Service status and dependencies

## 7. Idempotency

### 7.1 Idempotent Operations
- **ID**: FR-013
- **Description**: System must support idempotent payment operations
- **Business Rules**:
  - Idempotency keys prevent duplicate payments
  - Keys expire after configured time
  - Same key returns same result

## 8. Transaction Management

### 8.1 Transaction Logging
- **ID**: FR-014
- **Description**: System must log all transaction events
- **Logged Events**:
  - Payment created
  - Payment processed
  - Payment status changed
  - Refund initiated
  - Webhook received
- **Business Rules**:
  - Logs are immutable
  - Logs include correlation IDs for tracing

