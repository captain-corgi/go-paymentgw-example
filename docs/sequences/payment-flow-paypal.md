# PayPal Payment Flow Sequence Diagram

## Complete Payment Flow

```mermaid
sequenceDiagram
    participant Customer
    participant Merchant as Merchant Website
    participant API as Payment Gateway API
    participant DB as PostgreSQL
    participant PayPal as PayPal API
    
    Note over Customer,PayPal: 1. Order Creation
    Customer->>Merchant: Click "Pay with PayPal"
    Merchant->>API: POST /api/v1/payments
    activate API
    
    API->>API: Validate request
    API->>DB: Create payment record (status: pending)
    DB-->>API: Payment created
    
    API->>PayPal: Get OAuth Token
    PayPal-->>API: Access Token
    
    API->>PayPal: Create Order
    Note right of API: POST /v2/checkout/orders<br/>amount, currency, return_url
    
    PayPal->>PayPal: Create order
    PayPal-->>API: Order (id, approval_url)
    
    API->>DB: UPDATE payment (provider_transaction_id, approval_url)
    API-->>Merchant: Payment response with approval_url
    deactivate API
    
    Note over Customer,PayPal: 2. Customer Approval
    Merchant-->>Customer: Redirect to approval_url
    Customer->>PayPal: Redirected to PayPal
    
    PayPal->>PayPal: Display PayPal checkout
    Note right of PayPal: - Login to PayPal<br/>- Select payment method<br/>- Approve payment
    
    Customer->>PayPal: Approve payment
    PayPal->>PayPal: Update order status to APPROVED
    
    PayPal-->>Customer: Redirect to return_url
    Customer->>Merchant: Redirected back with order ID
    
    Note over Customer,PayPal: 3. Order Capture
    Merchant->>API: POST /api/v1/payments/{id}/capture
    activate API
    
    API->>DB: SELECT payment
    DB-->>API: Payment details
    
    API->>PayPal: Capture Order
    Note right of API: POST /v2/checkout/orders/{id}/capture
    
    PayPal->>PayPal: Process capture
    PayPal-->>API: Capture response (status: COMPLETED)
    
    API->>DB: UPDATE payment status = succeeded
    API->>DB: INSERT transaction log
    DB-->>API: Updated
    
    API-->>Merchant: Capture response
    deactivate API
    Merchant-->>Customer: Display success page
    
    Note over Customer,PayPal: 4. Webhook Notification (Async)
    PayPal->>API: POST /api/v1/webhooks/paypal
    Note right of PayPal: Event: PAYMENT.CAPTURE.COMPLETED<br/>PayPal-Transmission headers
    activate API
    
    API->>API: Extract webhook headers
    API->>API: Verify webhook signature
    Note right of API: Using webhook ID,<br/>certificate, and signature
    
    alt Signature Valid
        API->>API: Parse event data
        API->>DB: SELECT payment by provider_transaction_id
        DB-->>API: Payment record
        
        alt Already processed
            API-->>PayPal: HTTP 200 OK (idempotent)
        else Not processed
            API->>DB: UPDATE payment status
            API->>DB: INSERT webhook event log
            API-->>PayPal: HTTP 200 OK
        end
    else Signature Invalid
        API->>API: Log security incident
        API-->>PayPal: HTTP 400 Bad Request
    end
    deactivate API
```

## PayPal Order Status Flow

```mermaid
stateDiagram-v2
    [*] --> CREATED
    CREATED --> APPROVED: Customer approves
    CREATED --> VOIDED: Timeout/Cancel
    APPROVED --> COMPLETED: Capture successful
    APPROVED --> FAILED: Capture failed
    COMPLETED --> PARTIALLY_REFUNDED: Partial refund
    COMPLETED --> REFUNDED: Full refund
    PARTIALLY_REFUNDED --> REFUNDED: Remaining refunded
    FAILED --> [*]
    VOIDED --> [*]
    REFUNDED --> [*]
```

## Refund Flow

```mermaid
sequenceDiagram
    participant Merchant
    participant API as Payment Gateway API
    participant DB as PostgreSQL
    participant PayPal as PayPal API
    
    Merchant->>API: POST /api/v1/refunds
    activate API
    
    API->>DB: SELECT payment
    DB-->>API: Payment details (capture_id)
    
    API->>API: Validate refund
    
    API->>DB: INSERT refund record
    DB-->>API: Refund created
    
    API->>PayPal: Get OAuth Token
    PayPal-->>API: Access Token
    
    API->>PayPal: Refund Capture
    Note right of API: POST /v2/payments/captures/{id}/refund<br/>amount, note
    
    PayPal->>PayPal: Process refund
    PayPal-->>API: Refund response (COMPLETED)
    
    API->>DB: UPDATE refund status = succeeded
    API-->>Merchant: Refund response
    deactivate API
    
    PayPal->>API: Webhook: PAYMENT.CAPTURE.REFUNDED
    API->>DB: Confirm refund in database
```

## Subscription/Recurring Payment Flow

```mermaid
sequenceDiagram
    participant Merchant
    participant API as Payment Gateway API
    participant PayPal as PayPal API
    
    Merchant->>API: Create subscription plan
    API->>PayPal: Create Plan
    PayPal-->>API: Plan ID
    
    Merchant->>API: Create subscription
    API->>PayPal: Create Subscription
    PayPal-->>API: Subscription (approval_url)
    
    Note over Merchant,PayPal: Customer approves...
    
    PayPal->>API: Webhook: BILLING.SUBSCRIPTION.ACTIVATED
    API->>API: Store subscription details
    
    Note over PayPal,API: Recurring charges...
    
    PayPal->>API: Webhook: PAYMENT.SALE.COMPLETED
    API->>API: Process recurring payment
```

## Error Handling

```mermaid
flowchart TD
    A[Create Order] --> B{Order Created?}
    B -->|Success| C[Customer Approval]
    B -->|Failed| D[Show Error]
    
    C --> E{Customer Approved?}
    E -->|Yes| F[Capture Order]
    E -->|No - Canceled| G[Order Voided]
    E -->|Timeout| H[Order Expired]
    
    F --> I{Capture Success?}
    I -->|Yes| J[Payment Completed]
    I -->|No| K[Capture Failed]
    
    K --> L{Retryable?}
    L -->|Yes| M[Retry Capture]
    L -->|No| N[Show Final Error]
    
    M --> F
```

## Key Integration Points

### 1. Get OAuth Token

```go
func GetAccessToken() (string, error) {
    auth := base64.StdEncoding.EncodeToString(
        []byte(clientID + ":" + clientSecret))
    
    req, _ := http.NewRequest("POST", 
        "https://api.paypal.com/v1/oauth2/token", 
        strings.NewReader("grant_type=client_credentials"))
    
    req.Header.Set("Authorization", "Basic "+auth)
    // ... execute request
}
```

### 2. Create Order

```go
order := &paypal.Order{
    Intent: "CAPTURE",
    PurchaseUnits: []paypal.PurchaseUnitRequest{{
        Amount: &paypal.PurchaseUnitAmount{
            Currency: "USD",
            Value:    "100.00",
        },
    }},
}

createdOrder, err := client.CreateOrder(ctx, "CAPTURE", purchaseUnits, nil, nil)
```

### 3. Capture Order

```go
capture, err := client.CaptureOrder(ctx, orderID, paypal.CaptureOrderRequest{})
```

### 4. Verify Webhook

```go
isValid := client.VerifyWebhookSignature(
    transmissionID,
    transmissionTime,
    webhookID,
    string(body),
    certURL,
    authAlgo,
    transmissionSig,
)
```

## PayPal Webhook Events

| Event Type | Description | Action |
|-----------|-------------|--------|
| `CHECKOUT.ORDER.APPROVED` | Order approved by customer | Trigger capture |
| `PAYMENT.CAPTURE.COMPLETED` | Payment captured successfully | Update to succeeded |
| `PAYMENT.CAPTURE.DENIED` | Payment capture denied | Update to failed |
| `PAYMENT.CAPTURE.REFUNDED` | Payment refunded | Update refund status |
| `CUSTOMER.DISPUTE.CREATED` | Dispute opened | Alert merchant |
| `BILLING.SUBSCRIPTION.ACTIVATED` | Subscription activated | Store subscription |

## Integration Checklist

- [ ] Configure PayPal Client ID and Secret
- [ ] Set up webhook endpoint
- [ ] Configure webhook ID
- [ ] Implement OAuth token management
- [ ] Implement signature verification
- [ ] Handle order creation
- [ ] Handle order capture
- [ ] Implement refund flow
- [ ] Test with PayPal sandbox
- [ ] Handle all webhook events
- [ ] Implement token caching
- [ ] Set up monitoring
- [ ] Test error scenarios

## Resources

- [PayPal Checkout Integration](https://developer.paypal.com/docs/checkout/)
- [PayPal Orders API](https://developer.paypal.com/docs/api/orders/v2/)
- [PayPal Webhooks](https://developer.paypal.com/docs/api-basics/notifications/webhooks/)
- [PayPal Go SDK](https://github.com/logpacker/PayPal-Go-SDK)

