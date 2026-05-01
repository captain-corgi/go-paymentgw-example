# API Endpoints Documentation

## Base URL

```
http://localhost:8080/api/v1
```

## Authentication

All API requests require authentication via API key in the header:

```http
Authorization: Bearer <secret_api_key>
```

## Common Headers

```http
Content-Type: application/json
Accept: application/json
X-Idempotency-Key: unique-request-id (optional, for POST requests)
X-Request-ID: correlation-id (optional, for tracing)
```

## Endpoints Overview

| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/payments` | Create a new payment |
| GET | `/payments/:id` | Get payment details |
| GET | `/payments` | List payments with filters |
| POST | `/refunds` | Create a refund |
| GET | `/refunds/:id` | Get refund details |
| POST | `/webhooks/stripe` | Stripe webhook handler |
| POST | `/webhooks/paypal` | PayPal webhook handler |
| POST | `/webhooks/zalopay` | ZaloPay callback handler |
| GET | `/webhooks/vnpay` | VNPay IPN handler |
| GET | `/health` | Basic health check |
| GET | `/ready` | Readiness check |
| GET | `/metrics` | Prometheus metrics |

---

## Payment Endpoints

### Create Payment

Create a new payment transaction.

**Endpoint:** `POST /api/v1/payments`

**Request:**

```json
{
  "amount": 10000,
  "currency": "VND",
  "provider": "vnpay",
  "payment_method": "bank_transfer",
  "customer": {
    "id": "cust_123",
    "email": "customer@example.com",
    "name": "Nguyen Van A",
    "phone": "+84901234567"
  },
  "metadata": {
    "order_id": "ORD-12345",
    "description": "Payment for order #12345"
  },
  "return_url": "https://example.com/payment/return",
  "cancel_url": "https://example.com/payment/cancel"
}
```

**Response:** `201 Created`

```json
{
  "id": "pay_1a2b3c4d",
  "payment_id": "PAY-20240101-ABC123",
  "status": "pending",
  "amount": 10000,
  "currency": "VND",
  "provider": "vnpay",
  "payment_method": "bank_transfer",
  "payment_url": "https://sandbox.vnpayment.vn/paymentv2/...",
  "customer": {
    "id": "cust_123",
    "email": "customer@example.com",
    "name": "Nguyen Van A"
  },
  "metadata": {
    "order_id": "ORD-12345",
    "description": "Payment for order #12345"
  },
  "created_at": "2024-01-01T10:00:00Z",
  "expires_at": "2024-01-01T10:15:00Z"
}
```

**Idempotency:**

Include `X-Idempotency-Key` header to prevent duplicate payments:

```http
X-Idempotency-Key: order-12345-payment-attempt-1
```

**Error Responses:**

```json
// 400 Bad Request - Invalid input
{
  "error": {
    "code": "invalid_request",
    "message": "Invalid payment amount",
    "details": {
      "field": "amount",
      "issue": "must be positive"
    }
  }
}

// 409 Conflict - Duplicate idempotency key
{
  "error": {
    "code": "duplicate_request",
    "message": "Request already processed",
    "original_response": { /* cached response */ }
  }
}

// 429 Too Many Requests
{
  "error": {
    "code": "rate_limit_exceeded",
    "message": "Too many requests",
    "retry_after": 60
  }
}
```

---

### Get Payment

Retrieve payment details by ID.

**Endpoint:** `GET /api/v1/payments/:id`

**Response:** `200 OK`

```json
{
  "id": "pay_1a2b3c4d",
  "payment_id": "PAY-20240101-ABC123",
  "status": "succeeded",
  "amount": 10000,
  "currency": "VND",
  "provider": "vnpay",
  "provider_transaction_id": "20240101123456",
  "payment_method": "bank_transfer",
  "customer": {
    "id": "cust_123",
    "email": "customer@example.com",
    "name": "Nguyen Van A"
  },
  "metadata": {
    "order_id": "ORD-12345"
  },
  "created_at": "2024-01-01T10:00:00Z",
  "updated_at": "2024-01-01T10:05:00Z",
  "processed_at": "2024-01-01T10:05:00Z"
}
```

**Error Responses:**

```json
// 404 Not Found
{
  "error": {
    "code": "payment_not_found",
    "message": "Payment not found"
  }
}
```

---

### List Payments

List payments with filtering and pagination.

**Endpoint:** `GET /api/v1/payments`

**Query Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `customer_id` | string | Filter by customer ID |
| `status` | string | Filter by status (pending, succeeded, failed) |
| `provider` | string | Filter by provider |
| `from_date` | string | Start date (ISO 8601) |
| `to_date` | string | End date (ISO 8601) |
| `limit` | integer | Page size (default: 20, max: 100) |
| `offset` | integer | Offset for pagination |
| `sort` | string | Sort field (created_at, amount) |
| `order` | string | Sort order (asc, desc) |

**Example Request:**

```
GET /api/v1/payments?customer_id=cust_123&status=succeeded&limit=10&offset=0
```

**Response:** `200 OK`

```json
{
  "data": [
    {
      "id": "pay_1a2b3c4d",
      "payment_id": "PAY-20240101-ABC123",
      "status": "succeeded",
      "amount": 10000,
      "currency": "VND",
      "provider": "vnpay",
      "created_at": "2024-01-01T10:00:00Z"
    }
  ],
  "pagination": {
    "total": 45,
    "limit": 10,
    "offset": 0,
    "has_more": true
  }
}
```

---

## Refund Endpoints

### Create Refund

Create a refund for a completed payment.

**Endpoint:** `POST /api/v1/refunds`

**Request:**

```json
{
  "payment_id": "pay_1a2b3c4d",
  "amount": 5000,
  "reason": "customer_request",
  "metadata": {
    "refund_reason_details": "Customer requested partial refund"
  }
}
```

**Response:** `201 Created`

```json
{
  "id": "ref_4d3c2b1a",
  "refund_id": "REF-20240101-XYZ789",
  "payment_id": "pay_1a2b3c4d",
  "status": "pending",
  "amount": 5000,
  "currency": "VND",
  "reason": "customer_request",
  "metadata": {
    "refund_reason_details": "Customer requested partial refund"
  },
  "created_at": "2024-01-01T11:00:00Z"
}
```

**Error Responses:**

```json
// 400 Bad Request - Invalid refund amount
{
  "error": {
    "code": "invalid_refund_amount",
    "message": "Refund amount exceeds payment amount",
    "details": {
      "payment_amount": 10000,
      "refund_amount": 15000,
      "available_amount": 10000
    }
  }
}

// 409 Conflict - Payment not refundable
{
  "error": {
    "code": "payment_not_refundable",
    "message": "Payment cannot be refunded",
    "details": {
      "payment_status": "failed",
      "reason": "Only succeeded payments can be refunded"
    }
  }
}
```

---

### Get Refund

Retrieve refund details by ID.

**Endpoint:** `GET /api/v1/refunds/:id`

**Response:** `200 OK`

```json
{
  "id": "ref_4d3c2b1a",
  "refund_id": "REF-20240101-XYZ789",
  "payment_id": "pay_1a2b3c4d",
  "status": "succeeded",
  "amount": 5000,
  "currency": "VND",
  "provider_refund_id": "rf_abc123",
  "reason": "customer_request",
  "metadata": {
    "refund_reason_details": "Customer requested partial refund"
  },
  "created_at": "2024-01-01T11:00:00Z",
  "updated_at": "2024-01-01T11:05:00Z",
  "processed_at": "2024-01-01T11:05:00Z"
}
```

---

## Webhook Endpoints

### Stripe Webhook

Receive webhooks from Stripe.

**Endpoint:** `POST /api/v1/webhooks/stripe`

**Headers:**
```http
Stripe-Signature: t=1234567890,v1=signature_hash
```

**Response:** `200 OK`

```json
{
  "received": true
}
```

---

### PayPal Webhook

Receive webhooks from PayPal.

**Endpoint:** `POST /api/v1/webhooks/paypal`

**Headers:**
```http
Paypal-Transmission-Id: webhook_id
Paypal-Transmission-Time: timestamp
Paypal-Transmission-Sig: signature_hash
Paypal-Cert-Url: https://api-m.paypal.com/...
Paypal-Auth-Algo: SHA256withRSA
```

**Response:** `200 OK`

```json
{
  "received": true
}
```

---

### ZaloPay Callback

Receive callbacks from ZaloPay.

**Endpoint:** `POST /api/v1/webhooks/zalopay`

**Request:**
```json
{
  "data": "encrypted_data",
  "mac": "signature_hash"
}
```

**Response:** `200 OK`

```json
{
  "return_code": 1,
  "return_message": "success"
}
```

---

### VNPay IPN

Receive Instant Payment Notifications from VNPay.

**Endpoint:** `GET /api/v1/webhooks/vnpay`

**Query Parameters:**
```
vnp_Amount=1000000
vnp_TxnRef=PAY-20240101-ABC123
vnp_ResponseCode=00
vnp_SecureHash=signature_hash
... (other VNPay parameters)
```

**Response:** `200 OK`

```json
{
  "RspCode": "00",
  "Message": "Confirm Success"
}
```

---

## Health & Monitoring Endpoints

### Health Check

Basic health check endpoint.

**Endpoint:** `GET /health`

**Response:** `200 OK`

```json
{
  "status": "ok",
  "timestamp": "2024-01-01T10:00:00Z"
}
```

---

### Readiness Check

Check if service is ready to accept traffic.

**Endpoint:** `GET /ready`

**Response:** `200 OK`

```json
{
  "status": "ready",
  "checks": {
    "database": "ok",
    "stripe": "ok",
    "paypal": "ok",
    "zalopay": "ok",
    "vnpay": "ok"
  },
  "timestamp": "2024-01-01T10:00:00Z"
}
```

**Response:** `503 Service Unavailable`

```json
{
  "status": "not_ready",
  "checks": {
    "database": "ok",
    "stripe": "error",
    "paypal": "ok"
  },
  "timestamp": "2024-01-01T10:00:00Z"
}
```

---

### Metrics

Prometheus metrics endpoint.

**Endpoint:** `GET /metrics`

**Response:** `200 OK` (Prometheus format)

```
# HELP http_requests_total Total HTTP requests
# TYPE http_requests_total counter
http_requests_total{method="POST",path="/api/v1/payments",status="201"} 1234

# HELP payment_processing_duration_seconds Payment processing duration
# TYPE payment_processing_duration_seconds histogram
payment_processing_duration_seconds_bucket{provider="vnpay",le="0.1"} 450
payment_processing_duration_seconds_bucket{provider="vnpay",le="0.5"} 890
```

---

## Error Response Format

All error responses follow this format:

```json
{
  "error": {
    "code": "error_code",
    "message": "Human-readable error message",
    "details": {
      // Additional context (optional)
    },
    "request_id": "req_abc123",
    "timestamp": "2024-01-01T10:00:00Z"
  }
}
```

### Common Error Codes

| Code | HTTP Status | Description |
|------|-------------|-------------|
| `invalid_request` | 400 | Invalid request parameters |
| `authentication_required` | 401 | Missing or invalid API key |
| `forbidden` | 403 | Insufficient permissions |
| `resource_not_found` | 404 | Resource does not exist |
| `duplicate_request` | 409 | Idempotency key conflict |
| `rate_limit_exceeded` | 429 | Too many requests |
| `internal_error` | 500 | Internal server error |
| `service_unavailable` | 503 | Service temporarily unavailable |

---

## Rate Limiting

Rate limits are applied per API key:

- **Default**: 100 requests per minute
- **Burst**: 200 requests per minute (short bursts)

Rate limit headers in response:

```http
X-RateLimit-Limit: 100
X-RateLimit-Remaining: 95
X-RateLimit-Reset: 1641024000
```

When rate limit is exceeded:

```json
{
  "error": {
    "code": "rate_limit_exceeded",
    "message": "Rate limit exceeded",
    "retry_after": 60
  }
}
```

---

## Pagination

List endpoints support cursor-based pagination:

**Request:**
```
GET /api/v1/payments?limit=20&offset=0
```

**Response:**
```json
{
  "data": [ /* results */ ],
  "pagination": {
    "total": 150,
    "limit": 20,
    "offset": 0,
    "has_more": true
  }
}
```

---

## Idempotency

For POST requests, include an idempotency key to prevent duplicate operations:

```http
X-Idempotency-Key: unique-key-per-operation
```

- Keys are valid for 24 hours
- Same key returns same response (cached)
- Use UUIDs or order-specific identifiers

---

## Versioning

API version is specified in the URL path:

```
/api/v1/payments
```

Breaking changes will result in a new version (v2, v3, etc.).

---

## CORS

CORS is enabled for specified origins. Preflight requests are supported:

```http
OPTIONS /api/v1/payments

Access-Control-Allow-Origin: https://example.com
Access-Control-Allow-Methods: GET, POST, PUT, DELETE
Access-Control-Allow-Headers: Authorization, Content-Type, X-Idempotency-Key
```

---

## Request Examples with cURL

### Create Payment

```bash
curl -X POST https://api.example.com/api/v1/payments \
  -H "Authorization: Bearer <secret_api_key>" \
  -H "Content-Type: application/json" \
  -H "X-Idempotency-Key: order-12345-payment-1" \
  -d '{
    "amount": 10000,
    "currency": "VND",
    "provider": "vnpay",
    "payment_method": "bank_transfer",
    "customer": {
      "email": "customer@example.com",
      "name": "Nguyen Van A"
    }
  }'
```

### Get Payment

```bash
curl -X GET https://api.example.com/api/v1/payments/pay_1a2b3c4d \
  -H "Authorization: Bearer <secret_api_key>"
```

### List Payments

```bash
curl -X GET "https://api.example.com/api/v1/payments?status=succeeded&limit=10" \
  -H "Authorization: Bearer <secret_api_key>"
```

### Create Refund

```bash
curl -X POST https://api.example.com/api/v1/refunds \
  -H "Authorization: Bearer <secret_api_key>" \
  -H "Content-Type: application/json" \
  -d '{
    "payment_id": "pay_1a2b3c4d",
    "amount": 5000,
    "reason": "customer_request"
  }'
```
