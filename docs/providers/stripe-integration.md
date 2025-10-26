# Stripe Integration Guide

## Overview

Stripe is an international payment processing platform. This document describes integration details for the Payment Gateway.

## Configuration

```yaml
providers:
  stripe:
    api_key: "sk_test_..." 
    webhook_secret: "whsec_..."
    api_version: "2023-10-16"
    mode: "test" # test or live
```

## Authentication

Stripe uses API keys for authentication:
- **Secret Key** (`sk_test_...` or `sk_live_...`): Server-side operations
- **Publishable Key** (`pk_test_...` or `pk_live_...`): Client-side (not used in backend)

## Payment Flow

```mermaid
sequenceDiagram
    participant Client
    participant API
    participant Stripe

    Client->>API: POST /payments
    API->>Stripe: Create PaymentIntent
    Stripe-->>API: PaymentIntent (client_secret)
    API-->>Client: Payment response with client_secret
    Client->>Stripe: Confirm payment (client-side)
    Stripe->>API: Webhook: payment_intent.succeeded
    API->>API: Update payment status
```

## API Operations

### 1. Create Payment (Charge)

```go
// Using stripe-go library
params := &stripe.PaymentIntentParams{
    Amount:   stripe.Int64(amount),
    Currency: stripe.String(currency),
    PaymentMethodTypes: stripe.StringSlice([]string{
        "card",
    }),
}

pi, err := paymentintent.New(params)
```

### 2. Create Refund

```go
params := &stripe.RefundParams{
    PaymentIntent: stripe.String(paymentIntentID),
    Amount:        stripe.Int64(amount),
}

refund, err := refund.New(params)
```

### 3. Retrieve Payment

```go
pi, err := paymentintent.Get(paymentIntentID, nil)
```

## Webhook Verification

Stripe webhooks must be verified using signature:

```go
import (
    "github.com/stripe/stripe-go/v76/webhook"
)

event, err := webhook.ConstructEvent(
    payload,
    signatureHeader,
    webhookSecret,
)
```

### Webhook Events

| Event                           | Description       | Action                             |
| ------------------------------- | ----------------- | ---------------------------------- |
| `payment_intent.succeeded`      | Payment completed | Update payment status to succeeded |
| `payment_intent.payment_failed` | Payment failed    | Update payment status to failed    |
| `charge.refunded`               | Refund processed  | Update refund status to succeeded  |
| `payment_intent.canceled`       | Payment canceled  | Update payment status to cancelled |

## Error Handling

### Common Errors

```go
switch err.Type {
case stripe.ErrorTypeCard:
    // Card-related error
case stripe.ErrorTypeInvalidRequest:
    // Invalid parameters
case stripe.ErrorTypeAPI:
    // Stripe API error
case stripe.ErrorTypeAuthentication:
    // Invalid API key
case stripe.ErrorTypeRateLimit:
    // Too many requests
}
```

## Testing

### Test Cards

| Card Number         | Result             |
| ------------------- | ------------------ |
| 4242 4242 4242 4242 | Success            |
| 4000 0000 0000 0002 | Card declined      |
| 4000 0000 0000 9995 | Insufficient funds |

### Webhook Testing

Use Stripe CLI for local webhook testing:
```bash
stripe listen --forward-to localhost:8080/api/v1/webhooks/stripe
```

## Best Practices

1. **Idempotency Keys**: Always use idempotency keys for payment creation
2. **Webhook Verification**: Always verify webhook signatures
3. **Error Handling**: Handle all error types appropriately
4. **Retry Logic**: Implement exponential backoff for retries
5. **Logging**: Log all Stripe API interactions with correlation IDs

## Rate Limits

- Standard: 100 requests/second
- Read operations: Higher limits
- Use exponential backoff on rate limit errors

## Library

```go
import "github.com/stripe/stripe-go/v76"
```

**Version**: v76 (latest stable)

## Resources

- [Stripe API Documentation](https://stripe.com/docs/api)
- [Stripe Go Library](https://github.com/stripe/stripe-go)
- [Webhooks Guide](https://stripe.com/docs/webhooks)

