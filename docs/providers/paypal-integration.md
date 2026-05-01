# PayPal Integration Guide

## Overview

PayPal is a widely-used international payment platform. This document describes integration details for the Payment Gateway.

## Configuration

```yaml
providers:
  paypal:
    client_id: "YOUR_CLIENT_ID"
    client_secret: "YOUR_CLIENT_SECRET"
    mode: "sandbox" # sandbox or live
    webhook_id: "YOUR_WEBHOOK_ID"
```

## Authentication

PayPal uses OAuth 2.0 for authentication:
- **Client ID**: Public identifier for your app
- **Client Secret**: Secret key for authentication
- **Access Token**: Short-lived token obtained via OAuth

```go
// Get access token
token, err := paypal.GetAccessToken(clientID, clientSecret)
```

## Payment Flow

```mermaid
sequenceDiagram
    participant Client
    participant API
    participant PayPal

    Client->>API: POST /payments
    API->>PayPal: Create Order
    PayPal-->>API: Order ID + approval_url
    API-->>Client: Payment response with approval_url
    Client->>PayPal: Redirect to approval_url
    PayPal->>PayPal: Customer approves payment
    PayPal-->>Client: Redirect to return_url
    Client->>API: Payment approved notification
    API->>PayPal: Capture Order
    PayPal-->>API: Capture response
    API->>API: Update payment status
```

## API Operations

### 1. Create Order

```go
import "github.com/logpacker/PayPal-Go-SDK"

func CreateOrder(amount string, currency string) (*paypal.Order, error) {
    order := &paypal.Order{
        Intent: "CAPTURE",
        PurchaseUnits: []paypal.PurchaseUnitRequest{
            {
                Amount: &paypal.PurchaseUnitAmount{
                    Currency: currency,
                    Value:    amount,
                },
            },
        },
        ApplicationContext: &paypal.ApplicationContext{
            ReturnURL: "https://yoursite.com/payment/return",
            CancelURL: "https://yoursite.com/payment/cancel",
        },
    }
    
    createdOrder, err := client.CreateOrder(ctx, "CAPTURE", purchaseUnits, nil, nil)
    return createdOrder, err
}
```

### 2. Capture Order

```go
func CaptureOrder(orderID string) (*paypal.CaptureOrderResponse, error) {
    capture, err := client.CaptureOrder(ctx, orderID, paypal.CaptureOrderRequest{})
    return capture, err
}
```

### 3. Refund Payment

```go
func RefundPayment(captureID string, amount *paypal.Money) (*paypal.RefundResponse, error) {
    refund := paypal.RefundRequest{
        Amount: amount,
    }
    
    response, err := client.RefundCapture(ctx, captureID, refund)
    return response, err
}
```

### 4. Get Order Details

```go
func GetOrder(orderID string) (*paypal.Order, error) {
    order, err := client.GetOrder(ctx, orderID)
    return order, err
}
```

## Webhook Verification

PayPal webhooks must be verified using certificates:

```go
import (
    "errors"
    "io"
    "net/http"

    "github.com/logpacker/PayPal-Go-SDK"
)

func VerifyWebhook(req *http.Request) error {
    transmissionID := req.Header.Get("Paypal-Transmission-Id")
    transmissionTime := req.Header.Get("Paypal-Transmission-Time")
    certURL := req.Header.Get("Paypal-Cert-Url")
    authAlgo := req.Header.Get("Paypal-Auth-Algo")
    transmissionSig := req.Header.Get("Paypal-Transmission-Sig")
    
    webhookID := "YOUR_WEBHOOK_ID"
    
    if transmissionID == "" || transmissionTime == "" || certURL == "" ||
        authAlgo == "" || transmissionSig == "" {
        return errors.New("missing paypal webhook verification headers")
    }
    if err := validatePayPalCertURL(certURL); err != nil {
        return err
    }

    body, err := io.ReadAll(io.LimitReader(req.Body, 1<<20))
    if err != nil {
        return err
    }
    
    isValid := client.VerifyWebhookSignature(
        transmissionID,
        transmissionTime,
        webhookID,
        string(body),
        certURL,
        authAlgo,
        transmissionSig,
    )
    
    if !isValid {
        return errors.New("invalid webhook signature")
    }
    
    return nil
}
```

### Webhook Events

| Event Type                  | Description                | Action                             |
| --------------------------- | -------------------------- | ---------------------------------- |
| `CHECKOUT.ORDER.APPROVED`   | Order approved by customer | Capture the order                  |
| `PAYMENT.CAPTURE.COMPLETED` | Payment captured           | Update payment status to succeeded |
| `PAYMENT.CAPTURE.DENIED`    | Payment denied             | Update payment status to failed    |
| `PAYMENT.CAPTURE.REFUNDED`  | Payment refunded           | Update refund status to succeeded  |
| `PAYMENT.CAPTURE.REVERSED`  | Payment reversed           | Handle chargeback                  |

## Order Status Flow

```mermaid
stateDiagram-v2
    [*] --> CREATED
    CREATED --> APPROVED: Customer approves
    CREATED --> VOIDED: Timeout/Cancel
    APPROVED --> COMPLETED: Capture successful
    APPROVED --> FAILED: Capture failed
    COMPLETED --> REFUNDED: Refund issued
    FAILED --> [*]
    VOIDED --> [*]
    REFUNDED --> [*]
```

## Error Handling

### Common Errors

```go
type PayPalError struct {
    Name    string `json:"name"`
    Message string `json:"message"`
    Details []struct {
        Field string `json:"field"`
        Issue string `json:"issue"`
    } `json:"details"`
}
```

**Error Types:**
- `INVALID_REQUEST` - Invalid parameters
- `AUTHENTICATION_FAILURE` - Invalid credentials
- `INSUFFICIENT_FUNDS` - Buyer has insufficient funds
- `INSTRUMENT_DECLINED` - Payment method declined
- `PAYER_ACCOUNT_LOCKED_OR_CLOSED` - Account issues
- `INTERNAL_SERVER_ERROR` - PayPal server error

## Testing

### Sandbox Credentials

Get sandbox credentials from [PayPal Developer Dashboard](https://developer.paypal.com/)

### Test Accounts

PayPal provides test buyer and seller accounts in sandbox mode.

### Test Cards

| Card Type  | Card Number      | CVV          | Expiry          |
| ---------- | ---------------- | ------------ | --------------- |
| Visa       | 4032035396183291 | Any 3 digits | Any future date |
| Mastercard | 5361017046830664 | Any 3 digits | Any future date |
| Amex       | 374596906244199  | Any 4 digits | Any future date |

## Best Practices

1. **OAuth Token Caching**: Cache access tokens (valid for ~8 hours)
2. **Idempotency**: Use PayPal's request ID for idempotent requests
3. **Webhook Verification**: Always verify webhook signatures
4. **Error Handling**: Implement retry logic with exponential backoff
5. **3D Secure**: Enable 3D Secure for card payments
6. **Currency Conversion**: Handle multi-currency transactions
7. **Payout Validation**: Validate recipient accounts before payouts

## Rate Limits

- **Sandbox**: 15 requests/second
- **Live**: 50 requests/second
- Use exponential backoff on rate limit errors

## Security

1. **Never expose Client Secret** on client-side
2. **Use HTTPS** for all API calls
3. **Verify webhooks** to prevent spoofing
4. **Validate amounts** before capture
5. **Log all transactions** for audit trail

## PayPal Checkout Integration

### Standard Integration

```javascript
// Client-side PayPal button
paypal.Buttons({
    createOrder: function(data, actions) {
        return fetch('/api/v1/payments', {
            method: 'POST',
            body: JSON.stringify({
                provider: 'paypal',
                amount: 100.00
            })
        })
        .then(res => res.json())
        .then(data => data.order_id);
    },
    onApprove: function(data, actions) {
        return fetch('/api/v1/payments/' + data.orderID + '/capture', {
            method: 'POST'
        })
        .then(res => res.json())
        .then(details => {
            alert('Transaction completed!');
        });
    }
}).render('#paypal-button-container');
```

## Library

```go
import "github.com/logpacker/PayPal-Go-SDK"
```

**Version**: Latest stable

## Resources

- [PayPal API Documentation](https://developer.paypal.com/docs/api/overview/)
- [PayPal Go SDK](https://github.com/logpacker/PayPal-Go-SDK)
- [Webhooks Guide](https://developer.paypal.com/docs/api-basics/notifications/webhooks/)
- [Testing Guide](https://developer.paypal.com/docs/api-basics/sandbox/)
