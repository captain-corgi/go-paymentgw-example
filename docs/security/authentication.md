# Authentication & Authorization

## Overview

The Payment Gateway implements multiple layers of security for authentication and authorization to protect sensitive payment operations.

## Authentication Methods

### 1. API Key Authentication

Primary authentication method for API access.

**Header Format:**
```http
Authorization: Bearer <secret_api_key>
```

**Key Types:**
- **Secret Key** (`sk_live_*`): Server-side operations, full access
- **Publishable Key** (`pk_live_*`): Client-side operations, limited access
- **Test Keys** (`sk_test_*`, `pk_test_*`): For development/testing

**Implementation:**
```go
func AuthMiddleware() gin.HandlerFunc {
    return func(c *gin.Context) {
        authHeader := c.GetHeader("Authorization")
        if authHeader == "" {
            c.JSON(401, gin.H{"error": "missing authorization header"})
            c.Abort()
            return
        }
        
        // Extract Bearer token
        parts := strings.Split(authHeader, " ")
        if len(parts) != 2 || parts[0] != "Bearer" {
            c.JSON(401, gin.H{"error": "invalid authorization format"})
            c.Abort()
            return
        }
        
        apiKey := parts[1]
        
        // Validate API key
        account, err := validateAPIKey(apiKey)
        if err != nil {
            c.JSON(401, gin.H{"error": "invalid api key"})
            c.Abort()
            return
        }
        
        // Store account in context
        c.Set("account", account)
        c.Next()
    }
}
```

### 2. Request Signing

For high-security operations, implement request signing.

**Signature Calculation:**
```go
import (
    "crypto/hmac"
    "crypto/sha256"
    "crypto/subtle"
    "encoding/hex"
)

func SignRequest(method, path, timestamp, body, secret string) string {
    message := fmt.Sprintf("%s\n%s\n%s\n%s", method, path, timestamp, body)
    
    h := hmac.New(sha256.New, []byte(secret))
    h.Write([]byte(message))
    
    return hex.EncodeToString(h.Sum(nil))
}
```

**Request Headers:**
```http
X-Signature: computed_signature
X-Timestamp: 1640000000
```

### 3. OAuth 2.0 (Future)

For third-party integrations:
- Authorization Code Flow
- Client Credentials Flow
- Refresh Token mechanism

## Authorization Model

### Role-Based Access Control (RBAC)

```mermaid
graph TD
    Admin[Admin Role] --> AllPerms[All Permissions]
    Merchant[Merchant Role] --> MerchantPerms[Merchant Permissions]
    Developer[Developer Role] --> DevPerms[Developer Permissions]
    ReadOnly[Read-Only Role] --> ReadPerms[Read Permissions]
    
    MerchantPerms --> CreatePayment[Create Payment]
    MerchantPerms --> CreateRefund[Create Refund]
    MerchantPerms --> ViewPayments[View Payments]
    
    DevPerms --> ManageKeys[Manage API Keys]
    DevPerms --> ViewLogs[View Logs]
    
    ReadPerms --> ViewPayments
```

### Permission Definitions

```go
type Permission string

const (
    PermissionCreatePayment   Permission = "payment:create"
    PermissionViewPayment     Permission = "payment:read"
    PermissionListPayments    Permission = "payment:list"
    PermissionCreateRefund    Permission = "refund:create"
    PermissionViewRefund      Permission = "refund:read"
    PermissionManageWebhooks  Permission = "webhook:manage"
    PermissionManageAPIKeys   Permission = "apikey:manage"
    PermissionViewAnalytics   Permission = "analytics:read"
)

type Role struct {
    Name        string
    Permissions []Permission
}

var Roles = map[string]Role{
    "admin": {
        Name: "Administrator",
        Permissions: []Permission{
            PermissionCreatePayment,
            PermissionViewPayment,
            PermissionListPayments,
            PermissionCreateRefund,
            PermissionViewRefund,
            PermissionManageWebhooks,
            PermissionManageAPIKeys,
            PermissionViewAnalytics,
        },
    },
    "merchant": {
        Name: "Merchant",
        Permissions: []Permission{
            PermissionCreatePayment,
            PermissionViewPayment,
            PermissionListPayments,
            PermissionCreateRefund,
            PermissionViewRefund,
        },
    },
    "readonly": {
        Name: "Read Only",
        Permissions: []Permission{
            PermissionViewPayment,
            PermissionListPayments,
            PermissionViewRefund,
        },
    },
}
```

### Permission Check Middleware

```go
func RequirePermission(perm Permission) gin.HandlerFunc {
    return func(c *gin.Context) {
        account := c.MustGet("account").(*Account)
        
        if !account.HasPermission(perm) {
            c.JSON(403, gin.H{"error": "insufficient permissions"})
            c.Abort()
            return
        }
        
        c.Next()
    }
}

// Usage
router.POST("/payments", 
    AuthMiddleware(),
    RequirePermission(PermissionCreatePayment),
    paymentHandler.Create)
```

## API Key Management

### Key Generation

```go
import (
    "crypto/rand"
    "encoding/base64"
)

func GenerateAPIKey(prefix string) (string, error) {
    bytes := make([]byte, 32)
    if _, err := rand.Read(bytes); err != nil {
        return "", err
    }
    
    key := base64.RawURLEncoding.EncodeToString(bytes)
    return fmt.Sprintf("%s_%s", prefix, key), nil
}

// Example keys
// sk_live_Ab3cdEf9g...  (Secret key - live)
// sk_test_12345XyZ...   (Secret key - test)
// pk_live_aBcDeF...     (Publishable key - live)
```

### Key Storage

```go
type APIKey struct {
    ID          string
    AccountID   string
    Key         string // Hashed
    KeyPrefix   string // First 8 chars for identification
    Type        KeyType // secret, publishable
    Environment string // live, test
    Permissions []Permission
    CreatedAt   time.Time
    ExpiresAt   *time.Time
    LastUsedAt  *time.Time
    IsActive    bool
}

// Hash API key before storage
func HashAPIKey(key string) string {
    hash := sha256.Sum256([]byte(key))
    return hex.EncodeToString(hash[:])
}

func VerifyAPIKeyHash(candidateKey, storedHash string) bool {
    candidateHash := HashAPIKey(candidateKey)
    return subtle.ConstantTimeCompare([]byte(candidateHash), []byte(storedHash)) == 1
}
```

### Key Rotation

```go
func RotateAPIKey(accountID string, oldKey string) (*APIKey, error) {
    // Generate new key
    newKey, err := GenerateAPIKey("sk_live")
    if err != nil {
        return nil, err
    }
    
    // Create new key record
    apiKey := &APIKey{
        AccountID:   accountID,
        Key:         HashAPIKey(newKey),
        KeyPrefix:   newKey[:8],
        Environment: "live",
        IsActive:    true,
        CreatedAt:   time.Now(),
    }
    
    // Save new key
    if err := repo.SaveAPIKey(apiKey); err != nil {
        return nil, err
    }
    
    // Schedule old key for deletion (grace period)
    expiresAt := time.Now().Add(30 * 24 * time.Hour)
    repo.ScheduleKeyDeletion(oldKey, expiresAt)
    
    return apiKey, nil
}
```

## Security Best Practices

### 1. API Key Security

- **Never log API keys** in plain text
- **Hash keys** before storage
- **Compare key hashes in constant time** to avoid timing attacks
- **Use environment variables** for key storage
- **Rotate keys** regularly
- **Revoke compromised keys** immediately
- **Set expiration** for temporary keys
- **Monitor usage** for anomalies

### 2. Request Validation

```go
func ValidateRequest(c *gin.Context) error {
    // Check timestamp (prevent replay attacks)
    timestamp := c.GetHeader("X-Timestamp")
    ts, err := strconv.ParseInt(timestamp, 10, 64)
    if err != nil {
        return errors.New("invalid timestamp")
    }
    
    // Reject requests older than 5 minutes
    if time.Since(time.Unix(ts, 0)) > 5*time.Minute {
        return errors.New("request expired")
    }
    
    // Verify signature
    signature := c.GetHeader("X-Signature")
    expected := SignRequest(
        c.Request.Method,
        c.Request.URL.Path,
        timestamp,
        getRequestBody(c),
        account.Secret,
    )
    
    if subtle.ConstantTimeCompare([]byte(signature), []byte(expected)) != 1 {
        return errors.New("invalid signature")
    }
    
    return nil
}
```

### 3. IP Whitelisting (Optional)

```go
type IPWhitelist struct {
    AccountID string
    IPRanges  []string // CIDR notation
}

func CheckIPWhitelist(c *gin.Context, account *Account) error {
    if !account.RequireIPWhitelist {
        return nil
    }
    
    clientIP := c.ClientIP()
    
    for _, ipRange := range account.WhitelistedIPs {
        if ipInRange(clientIP, ipRange) {
            return nil
        }
    }
    
    return errors.New("IP not whitelisted")
}
```

## Rate Limiting by Authentication

```go
func GetRateLimitByRole(role string) int {
    limits := map[string]int{
        "admin":    1000, // 1000 req/min
        "merchant": 200,  // 200 req/min
        "readonly": 100,  // 100 req/min
        "free":     10,   // 10 req/min
    }
    
    if limit, ok := limits[role]; ok {
        return limit
    }
    return 10 // Default
}
```

## Multi-Factor Authentication (MFA)

For sensitive operations (future enhancement):

```go
type MFAMethod string

const (
    MFAMethodTOTP MFAMethod = "totp"   // Time-based OTP
    MFAMethodSMS  MFAMethod = "sms"    // SMS code
    MFAMethodEmail MFAMethod = "email" // Email code
)

func RequireMFA(method MFAMethod) gin.HandlerFunc {
    return func(c *gin.Context) {
        account := c.MustGet("account").(*Account)
        
        if !account.MFAEnabled {
            c.Next()
            return
        }
        
        // Verify MFA code
        mfaCode := c.GetHeader("X-MFA-Code")
        if mfaCode == "" {
            c.JSON(401, gin.H{"error": "mfa_required"})
            c.Abort()
            return
        }
        
        if !verifyMFACode(account, method, mfaCode) {
            c.JSON(401, gin.H{"error": "invalid_mfa_code"})
            c.Abort()
            return
        }
        
        c.Next()
    }
}
```

## Audit Logging

```go
func LogAuthEvent(event AuthEvent) {
    log.WithFields(logrus.Fields{
        "event":      event.Type,
        "account_id": event.AccountID,
        "ip":         event.IPAddress,
        "user_agent": event.UserAgent,
        "request_id": event.RequestID,
        "timestamp":  event.Timestamp,
        "success":    event.Success,
    }).Info("auth event")
    
    // Store in database for compliance
    repo.SaveAuthEvent(event)
}
```

## Testing Authentication

```go
func TestAPIKeyAuth(t *testing.T) {
    tests := []struct {
        name       string
        authHeader string
        wantStatus int
    }{
        {
            name:       "valid api key",
            authHeader: "Bearer sk_test_validkey123",
            wantStatus: 200,
        },
        {
            name:       "missing auth header",
            authHeader: "",
            wantStatus: 401,
        },
        {
            name:       "invalid format",
            authHeader: "Invalid format",
            wantStatus: 401,
        },
        {
            name:       "invalid key",
            authHeader: "Bearer sk_test_invalidkey",
            wantStatus: 401,
        },
    }
    
    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            req := httptest.NewRequest("GET", "/payments", nil)
            if tt.authHeader != "" {
                req.Header.Set("Authorization", tt.authHeader)
            }
            
            w := httptest.NewRecorder()
            router.ServeHTTP(w, req)
            
            assert.Equal(t, tt.wantStatus, w.Code)
        })
    }
}
```

## Resources

- [OWASP API Security Top 10](https://owasp.org/www-project-api-security/)
- [OAuth 2.0 RFC](https://tools.ietf.org/html/rfc6749)
- [API Key Best Practices](https://cloud.google.com/endpoints/docs/openapi/when-why-api-key)
