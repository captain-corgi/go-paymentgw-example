# ZaloPay Integration Guide

## Overview

ZaloPay is a leading e-wallet and payment gateway in Vietnam. Integration requires MAC signature verification and callback handling.

## Configuration

```yaml
providers:
  zalopay:
    app_id: "YOUR_APP_ID"
    key1: "YOUR_KEY1"
    key2: "YOUR_KEY2"
    endpoint: "https://sb-openapi.zalopay.vn"
    callback_url: "https://yoursite.com/webhooks/zalopay"
```

## Payment Flow

```mermaid
sequenceDiagram
    participant Customer
    participant Merchant
    participant ZaloPay

    Customer->>Merchant: Initiate payment
    Merchant->>Merchant: Create order with MAC signature
    Merchant-->>Customer: Return order + ZaloPay URL
    Customer->>ZaloPay: Open ZaloPay app/web
    ZaloPay->>ZaloPay: Customer authorizes payment
    ZaloPay->>Merchant: Callback with MAC signature
    Merchant->>Merchant: Verify MAC signature
    Merchant->>Merchant: Update order status
    Merchant-->>ZaloPay: Return callback response
    ZaloPay-->>Customer: Payment result
```

## Order Creation

### Required Parameters

```go
type CreateOrderRequest struct {
    AppID       int    `json:"app_id"`
    AppUser     string `json:"app_user"`
    AppTime     int64  `json:"app_time"`      // Unix timestamp (ms)
    Amount      int64  `json:"amount"`        // Amount in VND
    AppTransID  string `json:"app_trans_id"`  // Merchant transaction ID
    EmbedData   string `json:"embed_data"`    // JSON string
    Item        string `json:"item"`          // JSON array of items
    Description string `json:"description"`
    BankCode    string `json:"bank_code"`     // Empty for ZaloPay wallet
    MAC         string `json:"mac"`           // HMAC signature
}
```

### MAC Signature Calculation

```go
import (
    "crypto/hmac"
    "crypto/sha256"
    "crypto/subtle"
    "encoding/hex"
    "fmt"
)

func GenerateMAC(appID int, appTransID string, appUser string, amount int64, appTime int64, embedData string, item string, key1 string) string {
    // Data format: appid|apptransid|appuser|amount|apptime|embeddata|item
    data := fmt.Sprintf("%d|%s|%s|%d|%d|%s|%s",
        appID, appTransID, appUser, amount, appTime, embedData, item)
    
    h := hmac.New(sha256.New, []byte(key1))
    h.Write([]byte(data))
    mac := hex.EncodeToString(h.Sum(nil))
    
    return mac
}
```

### Create Order Example

```go
func CreateZaloPayOrder(amount int64, description string) (*CreateOrderResponse, error) {
    appTime := time.Now().UnixMilli()
    appTransID := fmt.Sprintf("%s_%d", time.Now().Format("060102"), appTime)
    
    embedData := `{"redirecturl":"https://yoursite.com/payment/return"}`
    item := `[{"itemid":"item1","itemname":"Product","itemprice":100000,"itemquantity":1}]`
    
    mac := GenerateMAC(
        config.AppID,
        appTransID,
        "user123",
        amount,
        appTime,
        embedData,
        item,
        config.Key1,
    )
    
    req := CreateOrderRequest{
        AppID:       config.AppID,
        AppUser:     "user123",
        AppTime:     appTime,
        Amount:      amount,
        AppTransID:  appTransID,
        EmbedData:   embedData,
        Item:        item,
        Description: description,
        BankCode:    "",
        MAC:         mac,
    }
    
    // Send POST request to ZaloPay API
    resp, err := httpPost(config.Endpoint+"/v2/create", req)
    return resp, err
}
```

## Callback Handling

### Callback Parameters

ZaloPay sends callback with these parameters:

```json
{
  "data": "{\"app_id\":2553,\"app_trans_id\":\"...\",\"app_time\":...,\"amount\":...,\"embed_data\":\"...\",\"item\":\"...\",\"zp_trans_id\":...,\"server_time\":...,\"channel\":...,\"merchant_user_id\":\"...\",\"user_fee_amount\":...,\"discount_amount\":...}",
  "mac": "computed_mac_signature"
}
```

### Verify Callback Signature

```go
func VerifyCallback(data string, mac string, key2 string) error {
    h := hmac.New(sha256.New, []byte(key2))
    h.Write([]byte(data))
    expectedMAC := hex.EncodeToString(h.Sum(nil))
    
    if subtle.ConstantTimeCompare([]byte(mac), []byte(expectedMAC)) != 1 {
        return errors.New("invalid MAC signature")
    }
    
    return nil
}
```

### Callback Response

```go
type CallbackResponse struct {
    ReturnCode    int    `json:"return_code"`    // 1 = success, -1 = failed
    ReturnMessage string `json:"return_message"`
}

// Success response
return CallbackResponse{
    ReturnCode:    1,
    ReturnMessage: "success",
}

// Failure response
return CallbackResponse{
    ReturnCode:    -1,
    ReturnMessage: "error message",
}
```

## Query Order Status

```go
type QueryOrderRequest struct {
    AppID      int    `json:"app_id"`
    AppTransID string `json:"app_trans_id"`
    MAC        string `json:"mac"`
}

func GenerateQueryMAC(appID int, appTransID string, key1 string) string {
    data := fmt.Sprintf("%d|%s|%s", appID, appTransID, key1)
    
    h := hmac.New(sha256.New, []byte(key1))
    h.Write([]byte(data))
    
    return hex.EncodeToString(h.Sum(nil))
}

func QueryOrder(appTransID string) (*QueryOrderResponse, error) {
    mac := GenerateQueryMAC(config.AppID, appTransID, config.Key1)
    
    req := QueryOrderRequest{
        AppID:      config.AppID,
        AppTransID: appTransID,
        MAC:        mac,
    }
    
    resp, err := httpPost(config.Endpoint+"/v2/query", req)
    return resp, err
}
```

## Refund

```go
type RefundRequest struct {
    AppID       int    `json:"app_id"`
    MRefundID   string `json:"m_refund_id"`   // Merchant refund ID
    Timestamp   int64  `json:"timestamp"`     // Unix timestamp (ms)
    ZPTransID   string `json:"zp_trans_id"`   // ZaloPay transaction ID
    Amount      int64  `json:"amount"`        // Refund amount
    Description string `json:"description"`
    MAC         string `json:"mac"`
}

func GenerateRefundMAC(appID int, zpTransID string, amount int64, description string, timestamp int64, key1 string) string {
    data := fmt.Sprintf("%d|%s|%d|%s|%d",
        appID, zpTransID, amount, description, timestamp)
    
    h := hmac.New(sha256.New, []byte(key1))
    h.Write([]byte(data))
    
    return hex.EncodeToString(h.Sum(nil))
}
```

## Response Codes

| Return Code | Description            |
| ----------- | ---------------------- |
| 1           | Success                |
| 2           | Transaction failed     |
| 3           | Transaction processing |
| -1          | Error                  |

## Bank Codes

For direct bank transfer, use bank codes:

| Bank           | Code    |
| -------------- | ------- |
| ZaloPay Wallet | (empty) |
| Vietcombank    | VCB     |
| Techcombank    | TCB     |
| VietinBank     | CTG     |
| BIDV           | BIDV    |
| ACB            | ACB     |
| Sacombank      | STB     |
| VPBank         | VPB     |
| MBBank         | MB      |

## Testing

### Sandbox Environment

```
Endpoint: https://sb-openapi.zalopay.vn
```

### Test Credentials

Request sandbox credentials from ZaloPay merchant support.

### Test Flow

1. Create order with test AppID
2. Use ZaloPay sandbox app for payment
3. Verify callback received
4. Query order status

## Best Practices

1. **MAC Verification**: Always verify MAC signature in callbacks
2. **Idempotency**: Use unique app_trans_id for each order
3. **Timestamp**: Use server time, ensure time sync
4. **Retry Logic**: Implement retry for API failures
5. **Callback URL**: Use HTTPS with valid SSL certificate
6. **Error Handling**: Handle all return codes appropriately
7. **Logging**: Log all requests and responses for debugging

## Error Handling

```go
type ZaloPayError struct {
    ReturnCode    int    `json:"return_code"`
    ReturnMessage string `json:"return_message"`
    SubReturnCode int    `json:"sub_return_code"`
    SubReturnMessage string `json:"sub_return_message"`
}
```

Common errors:
- Invalid MAC signature
- Duplicate app_trans_id
- Invalid amount
- Expired order
- Insufficient balance

## Libraries

```go
// HMAC utilities
import "github.com/zpmep/hmacutil"

// RSA utilities
import "github.com/zpmep/rsautil"
```

## Resources

- [ZaloPay API Documentation](https://docs.zalopay.vn/)
- [ZaloPay Developer Portal](https://developer.zalopay.vn/)
- [Integration Guide](https://docs.zalopay.vn/docs/guides/integration-guide/intro)
