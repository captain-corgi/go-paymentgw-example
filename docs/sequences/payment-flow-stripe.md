# Stripe Payment Flow Sequence Diagram

## Complete Payment Flow

```mermaid
sequenceDiagram
    participant Customer
    participant Merchant as Merchant Website
    participant API as Payment Gateway API
    participant DB as PostgreSQL
    participant Stripe as Stripe API
    
    Note over Customer,Stripe: 1. Payment Initiation
    Customer->>Merchant: Click "Pay with Card"
    Merchant->>API: POST /api/v1/payments
    activate API
    
    API->>API: Validate request
    API->>DB: Create payment record (status: pending)
    DB-->>API: Payment created
    
    API->>Stripe: Create PaymentIntent
    Note right of API: POST /v1/payment_intents<br/>amount, currency, metadata
    
    Stripe->>Stripe: Generate PaymentIntent
    Stripe-->>API: PaymentIntent (client_secret, id)
    
    API->>DB: Update payment (provider_transaction_id, client_secret)
    API-->>Merchant: Payment response
    deactivate API
    
    Note over Customer,Stripe: 2. Payment Confirmation (Client-side)
    Merchant-->>Customer: Return client_secret
    Customer->>Stripe: Confirm payment (Stripe.js)
    Note right of Customer: - Enter card details<br/>- 3D Secure if required
    
    Stripe->>Stripe: Process payment
    Stripe->>Stripe: Card authorization
    Stripe-->>Customer: Payment result
    
    Note over Customer,Stripe: 3. Webhook Notification (Asynchronous)
    Stripe->>API: POST /api/v1/webhooks/stripe
    Note right of Stripe: Event: payment_intent.succeeded<br/>Stripe-Signature header
    activate API
    
    API->>API: Extract Stripe-Signature header
    API->>API: Verify webhook signature
    Note right of API: Using webhook secret<br/>and request payload
    
    alt Signature Valid
        API->>API: Parse event data
        API->>DB: SELECT payment by provider_transaction_id
        DB-->>API: Payment record
        
        alt payment_intent.succeeded
            API->>DB: UPDATE payment status = succeeded
            API->>DB: INSERT transaction log
            DB-->>API: Updated
            
            API->>API: Emit payment succeeded event
            Note right of API: - Send notification<br/>- Update merchant system<br/>- Create invoice
            
            API-->>Stripe: HTTP 200 OK
        else payment_intent.payment_failed
            API->>DB: UPDATE payment status = failed
            API->>DB: Store error details
            API-->>Stripe: HTTP 200 OK
        else payment_intent.canceled
            API->>DB: UPDATE payment status = cancelled
            API-->>Stripe: HTTP 200 OK
        end
    else Signature Invalid
        API->>API: Log security incident
        API-->>Stripe: HTTP 400 Bad Request
    end
    deactivate API
    
    Note over Customer,Stripe: 4. Customer Sees Result
    Merchant->>API: GET /api/v1/payments/{id}
    activate API
    API->>DB: SELECT payment
    DB-->>API: Payment with status
    API-->>Merchant: Payment details
    deactivate API
    Merchant-->>Customer: Display payment result
```

## Stripe Payment Intent States

```mermaid
stateDiagram-v2
    [*] --> requires_payment_method
    requires_payment_method --> requires_confirmation: Payment method attached
    requires_confirmation --> requires_action: Confirmation required
    requires_confirmation --> processing: Confirmed
    requires_action --> processing: Action completed (3DS)
    processing --> succeeded: Payment successful
    processing --> requires_payment_method: Payment failed
    succeeded --> [*]
    
    requires_payment_method --> canceled: Timeout/Cancel
    requires_confirmation --> canceled: Timeout/Cancel
    requires_action --> canceled: User canceled
    canceled --> [*]
```

## Refund Flow

```mermaid
sequenceDiagram
    participant Merchant
    participant API as Payment Gateway API
    participant DB as PostgreSQL
    participant Stripe as Stripe API
    
    Merchant->>API: POST /api/v1/refunds
    Note right of Merchant: payment_id, amount, reason
    activate API
    
    API->>DB: SELECT payment
    DB-->>API: Payment details
    
    API->>API: Validate refund<br/>(amount, payment status)
    
    API->>DB: INSERT refund record (status: pending)
    DB-->>API: Refund created
    
    API->>Stripe: Create Refund
    Note right of API: POST /v1/refunds<br/>payment_intent, amount
    
    Stripe->>Stripe: Process refund
    Stripe-->>API: Refund response
    
    API->>DB: UPDATE refund status = succeeded
    API-->>Merchant: Refund response
    deactivate API
    
    Note over Merchant,Stripe: Webhook Confirmation (Async)
    Stripe->>API: Webhook: charge.refunded
    API->>DB: Confirm refund status
```

## Error Handling Flow

```mermaid
flowchart TD
    A[Payment Intent Created] --> B{Payment Processing}
    B -->|Success| C[Status: Succeeded]
    B -->|Card Declined| D[Status: Failed - card_declined]
    B -->|Insufficient Funds| E[Status: Failed - insufficient_funds]
    B -->|3DS Required| F[Requires Action]
    F -->|Customer Completes| G[Continue Processing]
    F -->|Customer Cancels| H[Status: Canceled]
    G --> B
    
    D --> I{Retryable?}
    E --> I
    I -->|Yes| J[Allow Retry with Different Card]
    I -->|No| K[Show Final Error]
    
    C --> L[Update Merchant System]
    H --> M[Log Cancellation]
    K --> N[Log Failure]
```

## Key Integration Points

### 1. Create PaymentIntent

```go
params := &stripe.PaymentIntentParams{
    Amount:   stripe.Int64(amount),
    Currency: stripe.String("usd"),
    PaymentMethodTypes: stripe.StringSlice([]string{"card"}),
    Metadata: map[string]string{
        "order_id": orderID,
    },
}

pi, err := paymentintent.New(params)
```

### 2. Verify Webhook

```go
event, err := webhook.ConstructEvent(
    payload,
    signatureHeader,
    webhookSecret,
)
```

### 3. Handle Payment Success

```go
switch event.Type {
case "payment_intent.succeeded":
    var paymentIntent stripe.PaymentIntent
    json.Unmarshal(event.Data.Raw, &paymentIntent)
    updatePaymentStatus(paymentIntent.ID, "succeeded")
}
```

## Stripe Webhook Events

| Event | Description | Action |
|-------|-------------|--------|
| `payment_intent.created` | PaymentIntent created | Log creation |
| `payment_intent.succeeded` | Payment successful | Update status to succeeded |
| `payment_intent.payment_failed` | Payment failed | Update status to failed, log reason |
| `payment_intent.canceled` | Payment canceled | Update status to canceled |
| `charge.refunded` | Refund processed | Update refund status |
| `charge.dispute.created` | Dispute opened | Alert merchant |

## Integration Checklist

- [ ] Configure Stripe API keys (test and live)
- [ ] Set up webhook endpoint
- [ ] Configure webhook secret
- [ ] Implement signature verification
- [ ] Handle all webhook events
- [ ] Test with Stripe test cards
- [ ] Implement 3D Secure flow
- [ ] Add error handling for all error codes
- [ ] Set up idempotency keys
- [ ] Test refund flow
- [ ] Monitor webhook delivery
- [ ] Set up Datadog alerts

## Resources

- [Stripe Payment Intents](https://stripe.com/docs/payments/payment-intents)
- [Stripe Webhooks](https://stripe.com/docs/webhooks)
- [Stripe Go Library](https://github.com/stripe/stripe-go)

