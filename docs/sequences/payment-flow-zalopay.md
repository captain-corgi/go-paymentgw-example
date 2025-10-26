# ZaloPay Payment Flow Sequence Diagram

## Complete Payment Flow

```mermaid
sequenceDiagram
    participant Customer
    participant Merchant as Merchant Website
    participant API as Payment Gateway API
    participant DB as PostgreSQL
    participant ZaloPay as ZaloPay API
    
    Note over Customer,ZaloPay: 1. Order Creation
    Customer->>Merchant: Click "Pay with ZaloPay"
    Merchant->>API: POST /api/v1/payments
    activate API
    
    API->>API: Validate request
    API->>DB: Create payment record (status: pending)
    DB-->>API: Payment created
    
    API->>API: Generate app_trans_id
    Note right of API: Format: YYMMDD_timestamp
    
    API->>API: Calculate MAC signature
    Note right of API: MAC = HMAC-SHA256(<br/>appid|apptransid|appuser|<br/>amount|apptime|embeddata|item,<br/>key1)
    
    API->>ZaloPay: Create Order
    Note right of API: POST /v2/create<br/>app_id, amount, app_trans_id, MAC
    
    ZaloPay->>ZaloPay: Verify MAC signature
    ZaloPay->>ZaloPay: Create order
    ZaloPay-->>API: Order response (return_code, order_url, zp_trans_token)
    
    alt return_code == 1 (Success)
        API->>DB: UPDATE payment (zp_trans_token, order_url)
        API-->>Merchant: Payment response with order_url
    else return_code != 1 (Failed)
        API->>DB: UPDATE payment status = failed
        API-->>Merchant: Error response
    end
    deactivate API
    
    Note over Customer,ZaloPay: 2. Customer Payment
    Merchant-->>Customer: Redirect/Show QR code
    
    alt Web Payment
        Customer->>ZaloPay: Open order_url
        ZaloPay->>ZaloPay: Display payment page
    else App Payment
        Customer->>ZaloPay: Scan QR code with ZaloPay app
    end
    
    Customer->>ZaloPay: Authorize payment
    Note right of Customer: - Login to ZaloPay<br/>- Enter PIN/biometric<br/>- Confirm payment
    
    ZaloPay->>ZaloPay: Process payment
    ZaloPay->>ZaloPay: Deduct from wallet/bank
    
    Note over Customer,ZaloPay: 3. Callback (Server-to-Server)
    ZaloPay->>API: POST /api/v1/webhooks/zalopay
    Note right of ZaloPay: data={encrypted_json}<br/>mac=signature
    activate API
    
    API->>API: Extract data and MAC
    API->>API: Verify MAC signature
    Note right of API: MAC = HMAC-SHA256(data, key2)<br/>Compare with received MAC
    
    alt MAC Valid
        API->>API: Parse JSON data
        Note right of API: Extract: app_trans_id,<br/>zp_trans_id, amount,<br/>server_time, status
        
        API->>DB: SELECT payment by app_trans_id
        DB-->>API: Payment record
        
        alt Payment not already processed
            alt status == 1 (Success)
                API->>DB: UPDATE payment status = succeeded
                API->>DB: Store zp_trans_id
                API->>DB: INSERT transaction log
                DB-->>API: Updated
                
                API->>API: Emit payment succeeded event
                
                API-->>ZaloPay: {"return_code": 1, "return_message": "success"}
            else status != 1 (Failed)
                API->>DB: UPDATE payment status = failed
                API-->>ZaloPay: {"return_code": 1, "return_message": "success"}
            end
        else Already processed (Idempotency)
            API-->>ZaloPay: {"return_code": 1, "return_message": "success"}
        end
    else MAC Invalid
        API->>API: Log security incident
        API-->>ZaloPay: {"return_code": -1, "return_message": "invalid MAC"}
    end
    deactivate API
    
    Note over Customer,ZaloPay: 4. Customer Return
    ZaloPay-->>Customer: Redirect to redirect_url
    Customer->>Merchant: Redirected with result
    
    Merchant->>API: GET /api/v1/payments/{id}
    activate API
    API->>DB: SELECT payment
    DB-->>API: Payment with status
    API-->>Merchant: Payment details
    deactivate API
    
    Merchant-->>Customer: Display payment result
```

## ZaloPay Order Status Flow

```mermaid
stateDiagram-v2
    [*] --> PENDING
    PENDING --> PROCESSING: Customer authorizes
    PENDING --> EXPIRED: Timeout (15 min)
    PROCESSING --> SUCCESS: Payment completed
    PROCESSING --> FAILED: Payment failed
    SUCCESS --> REFUNDED: Refund issued
    FAILED --> [*]
    EXPIRED --> [*]
    REFUNDED --> [*]
```

## Query Order Status

```mermaid
sequenceDiagram
    participant Merchant
    participant API as Payment Gateway API
    participant ZaloPay as ZaloPay API
    
    Note over Merchant,ZaloPay: Query if callback not received
    
    Merchant->>API: GET /api/v1/payments/{id}/status
    activate API
    
    API->>API: Generate query MAC
    Note right of API: MAC = HMAC-SHA256(<br/>appid|apptransid|key1)
    
    API->>ZaloPay: Query Order
    Note right of API: POST /v2/query<br/>app_id, app_trans_id, MAC
    
    ZaloPay->>ZaloPay: Verify MAC
    ZaloPay->>ZaloPay: Lookup order
    ZaloPay-->>API: Order status response
    
    API->>API: Parse response
    alt return_code == 1 (Success)
        API->>DB: UPDATE payment status
        API-->>Merchant: Current status
    else return_code == 2 (Failed)
        API-->>Merchant: Payment failed
    else return_code == 3 (Processing)
        API-->>Merchant: Payment processing
    end
    deactivate API
```

## Refund Flow

```mermaid
sequenceDiagram
    participant Merchant
    participant API as Payment Gateway API
    participant DB as PostgreSQL
    participant ZaloPay as ZaloPay API
    
    Merchant->>API: POST /api/v1/refunds
    activate API
    
    API->>DB: SELECT payment (zp_trans_id)
    DB-->>API: Payment details
    
    API->>API: Validate refund
    API->>DB: INSERT refund record
    
    API->>API: Generate m_refund_id
    API->>API: Calculate refund MAC
    Note right of API: MAC = HMAC-SHA256(<br/>appid|zptransid|amount|<br/>description|timestamp)
    
    API->>ZaloPay: Request Refund
    Note right of API: POST /v2/refund<br/>app_id, zp_trans_id,<br/>amount, m_refund_id, MAC
    
    ZaloPay->>ZaloPay: Verify MAC
    ZaloPay->>ZaloPay: Process refund
    ZaloPay-->>API: Refund response
    
    alt return_code == 1 (Success)
        API->>DB: UPDATE refund status = succeeded
        API-->>Merchant: Refund successful
    else return_code == 2 (Processing)
        API->>DB: UPDATE refund status = processing
        API-->>Merchant: Refund processing
    else return_code == 3 (Failed)
        API->>DB: UPDATE refund status = failed
        API-->>Merchant: Refund failed
    end
    deactivate API
```

## MAC Signature Calculation

```go
import (
    "crypto/hmac"
    "crypto/sha256"
    "encoding/hex"
)

// Create Order MAC
func CreateOrderMAC(appID int, appTransID, appUser string, 
                    amount int64, appTime int64, 
                    embedData, item, key1 string) string {
    data := fmt.Sprintf("%d|%s|%s|%d|%d|%s|%s",
        appID, appTransID, appUser, amount, appTime, embedData, item)
    
    h := hmac.New(sha256.New, []byte(key1))
    h.Write([]byte(data))
    return hex.EncodeToString(h.Sum(nil))
}

// Verify Callback MAC
func VerifyCallbackMAC(data, mac, key2 string) bool {
    h := hmac.New(sha256.New, []byte(key2))
    h.Write([]byte(data))
    expectedMAC := hex.EncodeToString(h.Sum(nil))
    return mac == expectedMAC
}
```

## Key Integration Points

### 1. Create Order

```go
req := CreateOrderRequest{
    AppID:       config.AppID,
    AppTransID:  GenerateAppTransID(),
    AppUser:     "user_" + userID,
    Amount:      amount,
    AppTime:     time.Now().UnixMilli(),
    EmbedData:   `{"redirecturl":"https://merchant.com/return"}`,
    Item:        `[{"itemid":"1","itemname":"Product","itemprice":10000}]`,
    Description: "Payment for order",
    BankCode:    "", // Empty for ZaloPay wallet
    MAC:         GenerateMAC(...),
}
```

### 2. Handle Callback

```go
type CallbackData struct {
    Data string `json:"data"`
    MAC  string `json:"mac"`
}

func HandleCallback(c *gin.Context) {
    var cb CallbackData
    c.BindJSON(&cb)
    
    // Verify MAC
    if !VerifyMAC(cb.Data, cb.MAC, config.Key2) {
        c.JSON(400, gin.H{"return_code": -1})
        return
    }
    
    // Parse data
    var orderData OrderData
    json.Unmarshal([]byte(cb.Data), &orderData)
    
    // Update payment
    UpdatePaymentStatus(orderData.AppTransID, orderData.Status)
    
    c.JSON(200, gin.H{
        "return_code":    1,
        "return_message": "success",
    })
}
```

## ZaloPay Return Codes

| Code | Description | Action |
|------|-------------|--------|
| 1 | Success | Update to succeeded |
| 2 | Failed | Update to failed |
| 3 | Processing | Keep as processing |
| -1 | Error | Log error, retry |

## Integration Checklist

- [ ] Configure ZaloPay App ID, Key1, Key2
- [ ] Implement MAC signature generation
- [ ] Implement MAC signature verification
- [ ] Set up callback endpoint (HTTPS required)
- [ ] Handle order creation
- [ ] Handle callback processing
- [ ] Implement idempotency checks
- [ ] Implement query order status
- [ ] Implement refund flow
- [ ] Test with ZaloPay sandbox
- [ ] Handle all return codes
- [ ] Set up monitoring
- [ ] Test timeout scenarios

## Resources

- [ZaloPay API Documentation](https://docs.zalopay.vn/)
- [ZaloPay Developer Portal](https://developer.zalopay.vn/)
- [ZaloPay Integration Guide](https://docs.zalopay.vn/docs/guides/integration-guide/intro)
- [HMAC Utilities](https://github.com/zpmep/hmacutil)

