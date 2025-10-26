# VNPay Integration Guide

## Overview

VNPay is a leading payment gateway in Vietnam. Integration requires generating payment URLs and handling IPN (Instant Payment Notification) callbacks.

## Configuration

```yaml
providers:
  vnpay:
    merchant_id: "YOUR_MERCHANT_ID"
    hash_secret: "YOUR_HASH_SECRET"
    payment_url: "https://sandbox.vnpayment.vn/paymentv2/vpcpay.html"
    api_url: "https://sandbox.vnpayment.vn/merchant_webapi/api/transaction"
    return_url: "https://yoursite.com/payment/return"
    mode: "sandbox" # sandbox or production
```

## Payment Flow

```mermaid
sequenceDiagram
    participant Customer
    participant Merchant
    participant VNPay

    Customer->>Merchant: Initiate payment
    Merchant->>Merchant: Generate payment URL with HMAC SHA256
    Merchant-->>Customer: Redirect to VNPay
    Customer->>VNPay: Enter payment details
    VNPay->>VNPay: Process payment
    VNPay-->>Customer: Redirect back to merchant
    VNPay->>Merchant: Send IPN (callback)
    Merchant->>Merchant: Verify HMAC signature
    Merchant->>Merchant: Update payment status
    Merchant-->>VNPay: Confirm IPN receipt
```

## Payment URL Generation

### Required Parameters

```go
type VNPayRequest struct {
    vnp_Version     string // "2.1.0"
    vnp_Command     string // "pay"
    vnp_TmnCode     string // Merchant code
    vnp_Amount      int64  // Amount in VND * 100
    vnp_CreateDate  string // YYYYMMDDHHmmss
    vnp_CurrCode    string // "VND"
    vnp_IpAddr      string // Customer IP
    vnp_Locale      string // "vn" or "en"
    vnp_OrderInfo   string // Payment description
    vnp_OrderType   string // Order type
    vnp_ReturnUrl   string // Return URL
    vnp_TxnRef      string // Transaction reference
    vnp_ExpireDate  string // YYYYMMDDHHmmss (optional)
}
```

### HMAC SHA256 Signature

```go
import (
    "crypto/hmac"
    "crypto/sha256"
    "encoding/hex"
    "sort"
    "strings"
)

func GenerateSignature(params map[string]string, secretKey string) string {
    // Sort parameters by key
    var keys []string
    for k := range params {
        if k != "vnp_SecureHash" {
            keys = append(keys, k)
        }
    }
    sort.Strings(keys)
    
    // Build query string
    var parts []string
    for _, k := range keys {
        parts = append(parts, k+"="+params[k])
    }
    data := strings.Join(parts, "&")
    
    // Calculate HMAC SHA256
    h := hmac.New(sha256.New, []byte(secretKey))
    h.Write([]byte(data))
    return hex.EncodeToString(h.Sum(nil))
}
```

### Example Payment URL

```
https://sandbox.vnpayment.vn/paymentv2/vpcpay.html?
vnp_Version=2.1.0&
vnp_Command=pay&
vnp_TmnCode=YOUR_TMN_CODE&
vnp_Amount=1000000&
vnp_CreateDate=20240101100000&
vnp_CurrCode=VND&
vnp_IpAddr=127.0.0.1&
vnp_Locale=vn&
vnp_OrderInfo=Payment for order 12345&
vnp_OrderType=other&
vnp_ReturnUrl=https://yoursite.com/return&
vnp_TxnRef=PAY-20240101-ABC123&
vnp_SecureHash=GENERATED_HASH
```

## IPN (Instant Payment Notification)

### IPN Parameters

VNPay sends IPN as GET parameters:

```
vnp_Amount=1000000
vnp_BankCode=NCB
vnp_BankTranNo=20240101123456
vnp_CardType=ATM
vnp_OrderInfo=Payment for order 12345
vnp_PayDate=20240101100530
vnp_ResponseCode=00
vnp_TmnCode=YOUR_TMN_CODE
vnp_TransactionNo=13456789
vnp_TxnRef=PAY-20240101-ABC123
vnp_SecureHash=HASH_FROM_VNPAY
```

### Response Codes

| Code | Description                              |
| ---- | ---------------------------------------- |
| 00   | Success                                  |
| 07   | Transaction suspected of fraud           |
| 09   | Card not registered for Internet Banking |
| 10   | Invalid card authentication              |
| 11   | Payment timeout                          |
| 12   | Card locked                              |
| 24   | Transaction cancelled                    |
| 51   | Insufficient balance                     |
| 65   | Daily transaction limit exceeded         |
| 75   | Payment bank under maintenance           |
| 79   | Invalid payment amount                   |

### IPN Response

```go
type IPNResponse struct {
    RspCode string `json:"RspCode"` // "00" for success
    Message string `json:"Message"` // "Confirm Success"
}
```

## Refund API

VNPay refund requires API call:

```go
type RefundRequest struct {
    vnp_RequestId   string // Unique request ID
    vnp_Version     string // "2.1.0"
    vnp_Command     string // "refund"
    vnp_TmnCode     string
    vnp_TransactionType string // "02" for full refund
    vnp_TxnRef      string // Original transaction ref
    vnp_Amount      int64
    vnp_TransactionNo string // VNPay transaction number
    vnp_TransDate   string // Original transaction date
    vnp_CreateBy    string // User who initiated refund
    vnp_CreateDate  string // Refund request date
    vnp_IpAddr      string
    vnp_OrderInfo   string
}
```

## Query Transaction Status

```go
type QueryRequest struct {
    vnp_RequestId   string
    vnp_Version     string // "2.1.0"
    vnp_Command     string // "querydr"
    vnp_TmnCode     string
    vnp_TxnRef      string
    vnp_OrderInfo   string
    vnp_TransactionDate string
    vnp_CreateDate  string
    vnp_IpAddr      string
}
```

## Best Practices

1. **Signature Verification**: Always verify vnp_SecureHash in IPN
2. **Idempotency**: Check transaction reference before processing IPN
3. **Timeout Handling**: Set appropriate payment expiration time
4. **Error Codes**: Handle all response codes appropriately
5. **Logging**: Log all VNPay interactions for reconciliation

## Testing

### Sandbox Credentials

Contact VNPay for sandbox credentials.

### Test Cards

Use VNPay-provided test card numbers in sandbox mode.

## Library

```go
import "github.com/lehuygiang28/vnpay"
```

Or implement custom integration following VNPay API specification.

## Resources

- [VNPay API Documentation](https://sandbox.vnpayment.vn/apis/docs/)
- [VNPay Merchant Portal](https://sandbox.vnpayment.vn/)

