# Webhook Signature Verification

## Overview

All incoming webhooks must be verified to ensure they originate from legitimate payment providers and haven't been tampered with.

## Provider-Specific Verification

### Stripe Webhook Verification

**Algorithm**: HMAC SHA256

```go
func DigestSecret(value string) string {
    digest := sha256.Sum256([]byte(value))
    return hex.EncodeToString(digest[:])
}
```

```go
import (
    "github.com/stripe/stripe-go/v76/webhook"
)

func VerifyStripeWebhook(payload []byte, signature, secret string) error {
    event, err := webhook.ConstructEvent(payload, signature, secret)
    if err != nil {
        return fmt.Errorf("invalid signature: %w", err)
    }
    return nil
}
```

**Headers**:
- `Stripe-Signature`: Contains timestamp and signature

**Format**: `t=<timestamp>,v1=<signature>`

### PayPal Webhook Verification

**Algorithm**: RSA SHA256 with PayPal certificates

```go
func VerifyPayPalWebhook(payload []byte, headers map[string]string, webhookID string) error {
    transmissionID := headers["Paypal-Transmission-Id"]
    transmissionTime := headers["Paypal-Transmission-Time"]
    certURL := headers["Paypal-Cert-Url"]
    authAlgo := headers["Paypal-Auth-Algo"]
    transmissionSig := headers["Paypal-Transmission-Sig"]

    if transmissionID == "" || transmissionTime == "" || certURL == "" ||
        authAlgo == "" || transmissionSig == "" || webhookID == "" {
        return errors.New("missing paypal webhook verification fields")
    }
    if err := validatePayPalCertURL(certURL); err != nil {
        return err
    }

    // Verify via PayPal's webhook verification API or an SDK wrapper.
    return paypalClient.VerifyWebhookSignature(
        transmissionID,
        transmissionTime,
        certURL,
        authAlgo,
        transmissionSig,
        webhookID,
        payload,
    )
}
```

**Headers**:
- `Paypal-Transmission-Id`: Unique webhook ID
- `Paypal-Transmission-Time`: Timestamp
- `Paypal-Transmission-Sig`: Signature
- `Paypal-Cert-Url`: Certificate URL
- `Paypal-Auth-Algo`: Signing algorithm

Only accept PayPal certificate URLs over HTTPS from documented PayPal hosts before fetching or passing them to an SDK to prevent SSRF.

### ZaloPay Callback Verification

**Algorithm**: HMAC SHA256 (MAC)

```go
import (
    "crypto/hmac"
    "crypto/sha256"
    "crypto/subtle"
    "encoding/hex"
)

func VerifyZaloPayCallback(data, mac, key string) error {
    h := hmac.New(sha256.New, []byte(key))
    h.Write([]byte(data))
    expectedMAC := hex.EncodeToString(h.Sum(nil))
    
    if subtle.ConstantTimeCompare([]byte(mac), []byte(expectedMAC)) != 1 {
        return errors.New("invalid MAC signature")
    }
    return nil
}
```

**Payload Structure**:
```json
{
    "data": "encrypted_payment_data",
    "mac": "hmac_sha256_signature"
}
```

### VNPay IPN Verification

**Algorithm**: HMAC SHA256

```go
func VerifyVNPayIPN(params map[string]string, hashSecret string) error {
    receivedHash := params["vnp_SecureHash"]
    signedParams := make(map[string]string, len(params))
    for k, v := range params {
        if k != "vnp_SecureHash" && k != "vnp_SecureHashType" {
            signedParams[k] = v
        }
    }
    
    // Sort parameters and build string
    var keys []string
    for k := range signedParams {
        keys = append(keys, k)
    }
    sort.Strings(keys)
    
    var parts []string
    for _, k := range keys {
        parts = append(parts, k+"="+signedParams[k])
    }
    data := strings.Join(parts, "&")
    
    // Calculate HMAC
    h := hmac.New(sha256.New, []byte(hashSecret))
    h.Write([]byte(data))
    expectedHash := hex.EncodeToString(h.Sum(nil))
    
    if subtle.ConstantTimeCompare([]byte(receivedHash), []byte(expectedHash)) != 1 {
        return errors.New("invalid signature")
    }
    return nil
}
```

## General Verification Flow

```mermaid
flowchart TD
    A[Receive Webhook] --> B{Extract Signature}
    B --> C[Retrieve Secret Key]
    C --> D[Compute Expected Signature]
    D --> E{Compare Signatures}
    E -->|Match| F[Process Webhook]
    E -->|Mismatch| G[Reject Webhook]
    F --> H[Return 200 OK]
    G --> I[Return 400 Bad Request]
    G --> J[Log Security Event]
```

## Security Best Practices

### 1. Constant-Time Signature Comparison

Use `crypto/subtle.ConstantTimeCompare` for all HMAC comparisons so signature validation does not leak timing information.

### 2. Timestamp Validation

Reject webhooks with old timestamps to prevent replay attacks:

```go
func ValidateTimestamp(timestamp int64, maxAge time.Duration) error {
    now := time.Now()
    eventTime := time.Unix(timestamp, 0)
    if eventTime.After(now.Add(5 * time.Minute)) {
        return errors.New("webhook timestamp is in the future")
    }
    if now.Sub(eventTime) > maxAge {
        return errors.New("webhook timestamp too old")
    }
    return nil
}
```

### 3. Idempotency Check

Check if webhook event was already processed:

```go
func IsWebhookProcessed(eventID string) bool {
    // Check in database
    var count int
    db.QueryRow("SELECT COUNT(*) FROM webhook_events WHERE event_id = $1", eventID).Scan(&count)
    return count > 0
}
```

### 4. IP Whitelisting (Optional)

Verify webhook origin IP against provider's IP ranges:

```go
func IsIPWhitelisted(ip string, whitelist []string) bool {
    clientIP, err := netip.ParseAddr(ip)
    if err != nil {
        return false
    }

    for _, allowedRange := range whitelist {
        prefix, err := netip.ParsePrefix(allowedRange)
        if err == nil && prefix.Contains(clientIP) {
            return true
        }
        allowedIP, err := netip.ParseAddr(allowedRange)
        if err == nil && allowedIP == clientIP {
            return true
        }
    }
    return false
}
```

### 5. Rate Limiting

Implement rate limiting for webhook endpoints:

```go
// Limit: 100 webhooks per minute per provider
limiter := rate.NewLimiter(rate.Limit(100/60), 100)
```

### 6. Request Body Limits

Apply a strict maximum body size before reading webhook payloads to avoid memory exhaustion from oversized requests.

## Verification Implementation

### Generic Webhook Handler

```go
type WebhookVerifier interface {
    Verify(payload []byte, headers map[string]string) error
    ProviderName() string
}

func HandleWebhook(w http.ResponseWriter, r *http.Request, verifier WebhookVerifier) {
    // Read payload
    r.Body = http.MaxBytesReader(w, r.Body, 1<<20) // 1 MiB
    payload, err := io.ReadAll(r.Body)
    if err != nil {
        http.Error(w, "Failed to read body", http.StatusBadRequest)
        return
    }
    
    // Extract headers
    headers := make(map[string]string)
    for k, v := range r.Header {
        if len(v) > 0 {
            headers[k] = v[0]
        }
    }
    
    // Verify signature
    if err := verifier.Verify(payload, headers); err != nil {
        log.Warn("Webhook verification failed", "provider", verifier.ProviderName())
        http.Error(w, "Invalid signature", http.StatusBadRequest)
        return
    }
    
    // Process webhook
    // ...
    
    w.WriteHeader(http.StatusOK)
}
```

## Testing

### Unit Testing with Mock Signatures

```go
func TestWebhookVerification(t *testing.T) {
    tests := []struct {
        name        string
        payload     []byte
        signature   string
        secret      string
        expectError bool
    }{
        {
            name:        "valid signature",
            payload:     []byte(`{"event": "payment.succeeded"}`),
            signature:   "valid_signature",
            secret:      "test_secret",
            expectError: false,
        },
        {
            name:        "invalid signature",
            payload:     []byte(`{"event": "payment.succeeded"}`),
            signature:   "invalid_signature",
            secret:      "test_secret",
            expectError: true,
        },
    }
    
    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            err := VerifyWebhook(tt.payload, tt.signature, tt.secret)
            if (err != nil) != tt.expectError {
                t.Errorf("expected error: %v, got: %v", tt.expectError, err)
            }
        })
    }
}
```

## Monitoring

### Metrics to Track

- Webhook received count (by provider)
- Verification success rate
- Verification failure count
- Processing latency
- Retry count

### Alerting

Set up alerts for:
- High verification failure rate (> 1%)
- Unusual webhook volume
- Repeated failed verifications from same source

## Error Handling

```go
type WebhookError struct {
    Code    string
    Message string
    Provider string
}

func (e *WebhookError) Error() string {
    return fmt.Sprintf("[%s] %s: %s", e.Provider, e.Code, e.Message)
}

// Error codes
const (
    ErrInvalidSignature   = "invalid_signature"
    ErrExpiredTimestamp   = "expired_timestamp"
    ErrMissingHeader      = "missing_header"
    ErrAlreadyProcessed   = "already_processed"
)
```

## Resources

- [Stripe Webhook Signatures](https://stripe.com/docs/webhooks/signatures)
- [PayPal Webhook Verification](https://developer.paypal.com/docs/api-basics/notifications/webhooks/notification-messages/#verify-webhook-signature)
- [ZaloPay Documentation](https://docs.zalopay.vn/)
- [VNPay API Specification](https://sandbox.vnpayment.vn/apis/docs/)
