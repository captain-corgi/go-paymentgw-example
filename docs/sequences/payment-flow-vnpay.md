# VNPay Payment Flow Sequence Diagram

## Complete Payment Flow

```mermaid
sequenceDiagram
    participant Customer
    participant Merchant as Merchant Website
    participant API as Payment Gateway API
    participant DB as PostgreSQL
    participant VNPay as VNPay Gateway
    participant Bank as Customer's Bank

    Note over Customer,Bank: 1. Payment Initiation
    Customer->>Merchant: Click "Pay with VNPay"
    Merchant->>API: POST /api/v1/payments
    activate API
    
    API->>API: Validate request
    API->>DB: Create payment record (status: pending)
    DB-->>API: Payment created
    
    API->>API: Generate VNPay payment URL
    Note right of API: - Build parameters<br/>- Sort alphabetically<br/>- Calculate HMAC SHA256<br/>- Append vnp_SecureHash
    
    API-->>Merchant: Payment response with payment_url
    deactivate API
    Merchant-->>Customer: Redirect to VNPay
    
    Note over Customer,Bank: 2. Payment Processing at VNPay
    Customer->>VNPay: Redirected to VNPay payment page
    VNPay->>VNPay: Display payment options
    Customer->>VNPay: Select bank and confirm
    
    VNPay->>Bank: Initiate bank transfer
    activate Bank
    Bank->>Bank: Authenticate customer
    Customer->>Bank: Enter OTP/credentials
    Bank->>Bank: Process payment
    Bank-->>VNPay: Payment result
    deactivate Bank
    
    Note over Customer,Bank: 3. Return to Merchant
    VNPay->>VNPay: Generate return URL with params
    Note right of VNPay: Parameters:<br/>- vnp_Amount<br/>- vnp_BankCode<br/>- vnp_ResponseCode<br/>- vnp_TxnRef<br/>- vnp_SecureHash
    
    VNPay-->>Customer: Redirect to return_url
    Customer->>Merchant: Redirected with payment result
    
    Note over Customer,Bank: 4. IPN Callback (Asynchronous)
    VNPay->>API: POST /api/v1/webhooks/vnpay (IPN)
    activate API
    
    API->>API: Extract IPN parameters
    API->>API: Verify vnp_SecureHash
    Note right of API: 1. Extract vnp_SecureHash<br/>2. Remove hash from params<br/>3. Sort params<br/>4. Build query string<br/>5. Calculate HMAC SHA256<br/>6. Compare hashes
    
    alt Signature Valid
        API->>API: Check response code
        alt vnp_ResponseCode == "00" (Success)
            API->>DB: SELECT payment by vnp_TxnRef
            DB-->>API: Payment record
            
            alt Payment not already processed
                API->>DB: UPDATE payment status = succeeded
                API->>DB: INSERT transaction log
                DB-->>API: Updated
                
                API->>API: Emit payment succeeded event
                Note right of API: - Send notification<br/>- Update merchant system<br/>- Create invoice
                
                API-->>VNPay: {"RspCode": "00", "Message": "Confirm Success"}
            else Payment already processed
                API-->>VNPay: {"RspCode": "02", "Message": "Order already confirmed"}
            end
        else Payment Failed
            API->>DB: UPDATE payment status = failed
            API->>DB: Store error details
            DB-->>API: Updated
            API-->>VNPay: {"RspCode": "00", "Message": "Confirm Success"}
        end
    else Signature Invalid
        API->>API: Log security incident
        API-->>VNPay: {"RspCode": "97", "Message": "Invalid Signature"}
    end
    deactivate API
    
    Note over Customer,Bank: 5. Customer Sees Result
    Merchant->>API: GET /api/v1/payments/{id}
    activate API
    API->>DB: SELECT payment
    DB-->>API: Payment with status
    API-->>Merchant: Payment details
    deactivate API
    Merchant-->>Customer: Display payment result
```

## VNPay Response Codes

| Response Code | Meaning | Action |
|--------------|---------|--------|
| 00 | Success | Update payment to succeeded |
| 07 | Transaction suspected of fraud | Update payment to failed, flag for review |
| 09 | Card not registered for Internet Banking | Update payment to failed |
| 10 | Customer entered wrong OTP/password more than allowed | Update payment to failed |
| 11 | Payment timeout | Update payment to failed |
| 12 | Card locked | Update payment to failed |
| 24 | Customer canceled transaction | Update payment to cancelled |
| 51 | Insufficient balance | Update payment to failed |
| 65 | Daily transaction limit exceeded | Update payment to failed |
| 75 | Payment bank under maintenance | Update payment to failed, allow retry |
| 79 | Transaction amount invalid | Update payment to failed |

## Payment URL Generation

```mermaid
flowchart TD
    A[Start] --> B[Collect Payment Parameters]
    B --> C[Add Required VNPay Parameters]
    C --> D[Sort Parameters Alphabetically]
    D --> E[Build Query String]
    E --> F[Calculate HMAC SHA256]
    F --> G[Append vnp_SecureHash]
    G --> H[Build Complete URL]
    H --> I[Return Payment URL]
    
    C --> C1[vnp_Version = 2.1.0]
    C --> C2[vnp_Command = pay]
    C --> C3[vnp_TmnCode]
    C --> C4[vnp_Amount = amount * 100]
    C --> C5[vnp_CreateDate]
    C --> C6[vnp_CurrCode = VND]
    C --> C7[vnp_IpAddr]
    C --> C8[vnp_Locale = vn]
    C --> C9[vnp_OrderInfo]
    C --> C10[vnp_ReturnUrl]
    C --> C11[vnp_TxnRef]
```

## IPN Signature Verification

```mermaid
flowchart TD
    A[Receive IPN] --> B[Extract vnp_SecureHash]
    B --> C[Remove SecureHash from parameters]
    C --> D[Sort parameters by key]
    D --> E[Build query string]
    E --> F[Calculate HMAC SHA256 with secret key]
    F --> G{Compare Hashes}
    G -->|Match| H[Process IPN]
    G -->|Mismatch| I[Reject IPN]
    H --> J[Check response code]
    J --> K{Response Code?}
    K -->|00| L[Update payment: succeeded]
    K -->|Other| M[Update payment: failed]
    L --> N[Insert transaction log]
    M --> N
    N --> O[Return success response]
    I --> P[Log security event]
    P --> Q[Return error response]
```

## Error Handling Flow

```mermaid
flowchart TD
    A[Payment Initiated] --> B{Payment Processing}
    B -->|Success| C[Status: Succeeded]
    B -->|Failed| D[Status: Failed]
    B -->|Timeout| E[Status: Failed]
    B -->|Cancelled| F[Status: Cancelled]
    
    D --> G{Is Retryable?}
    G -->|Yes| H[Allow Retry]
    G -->|No| I[Show Error Message]
    
    E --> J[Check with VNPay API]
    J --> K{Status Found?}
    K -->|Yes| L[Update from VNPay]
    K -->|No| M[Mark as Failed]
    
    F --> N[Log Cancellation]
    
    C --> O[Send Success Notification]
    I --> P[Send Failure Notification]
    M --> P
    N --> Q[Send Cancellation Notification]
```

## Key Security Measures

1. **HMAC SHA256 Signature**: All requests and responses are signed
2. **Timestamp Validation**: Check vnp_CreateDate is recent
3. **Idempotency**: Use vnp_TxnRef to prevent duplicate processing
4. **Parameter Validation**: Validate all parameters before processing
5. **Secure Logging**: Never log secret keys or full card numbers

## Integration Checklist

- [ ] Configure VNPay merchant credentials
- [ ] Implement payment URL generation with correct signature
- [ ] Set up IPN webhook endpoint
- [ ] Implement signature verification
- [ ] Handle all response codes
- [ ] Test with VNPay sandbox
- [ ] Implement idempotency checks
- [ ] Add comprehensive logging
- [ ] Set up monitoring and alerts
- [ ] Test error scenarios
- [ ] Verify webhook retry handling
- [ ] Document customer-facing error messages

