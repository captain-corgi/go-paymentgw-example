# PCI DSS Compliance

## Overview

PCI DSS (Payment Card Industry Data Security Standard) is a set of security standards designed to ensure that all companies that accept, process, store, or transmit credit card information maintain a secure environment.

## PCI DSS Compliance Level

Our Payment Gateway operates as a **Level 4 Merchant** (fewer than 1M transactions annually) but follows Level 1 standards as best practice.

## 12 Requirements of PCI DSS

### Requirement 1: Install and maintain a firewall configuration

**Implementation:**
- Network segmentation between payment gateway and other services
- Firewall rules restricting unnecessary inbound/outbound traffic
- DMZ for internet-facing services
- Regular firewall rule review

```yaml
# Docker network isolation
networks:
  frontend:
    driver: bridge
  backend:
    driver: bridge
    internal: true  # No external access
```

### Requirement 2: Do not use vendor-supplied defaults

**Implementation:**
- Change all default passwords immediately
- Remove unnecessary accounts
- Disable unused services and protocols
- Custom configuration for all systems

```bash
# Example: Change default PostgreSQL password
DB_PASSWORD=$(openssl rand -base64 32)
```

### Requirement 3: Protect stored cardholder data

**Critical Rule:** **NEVER store full card numbers, CVV, or PIN data**

**Our Approach:**
```go
// ✅ DO: Use provider tokenization
type Payment struct {
    ID              string
    ProviderToken   string  // Token from Stripe/PayPal
    Last4Digits     string  // Only last 4 digits
    CardBrand       string  // Visa, Mastercard, etc.
    // ❌ NEVER: CardNumber, CVV, PIN
}
```

**Data Classification:**

| Data Element                 | Store?  | Transmit?         | Protection         |
| ---------------------------- | ------- | ----------------- | ------------------ |
| Primary Account Number (PAN) | ❌ NO    | ✅ YES (encrypted) | Use tokenization   |
| Cardholder Name              | ✅ YES   | ✅ YES             | Encryption at rest |
| Expiration Date              | ✅ YES   | ✅ YES             | Encryption at rest |
| CVV/CVC                      | ❌ NEVER | ✅ YES (TLS only)  | Never store        |
| PIN                          | ❌ NEVER | ✅ YES (encrypted) | Never store        |

### Requirement 4: Encrypt transmission of cardholder data

**Implementation:**
- TLS 1.3 for all communications
- Strong cipher suites only
- Certificate validation
- HSTS headers

```go
// TLS Configuration
tlsConfig := &tls.Config{
    MinVersion: tls.VersionTLS13,
    CipherSuites: []uint16{
        tls.TLS_AES_128_GCM_SHA256,
        tls.TLS_AES_256_GCM_SHA384,
        tls.TLS_CHACHA20_POLY1305_SHA256,
    },
}
```

### Requirement 5: Protect all systems against malware

**Implementation:**
- Container scanning (Trivy, Clair)
- Regular security updates
- Minimal container images (Alpine)
- No unnecessary software

```dockerfile
# Use minimal base image
FROM golang:1.23-alpine AS builder

# Scan for vulnerabilities
RUN apk add --no-cache git
RUN go install github.com/aquasecurity/trivy@latest
```

### Requirement 6: Develop and maintain secure systems

**Implementation:**
- Secure coding practices
- Code review process
- Static code analysis (golangci-lint)
- Dependency vulnerability scanning
- Regular security updates

```bash
# Security scanning in CI/CD
golangci-lint run --enable=gosec
go list -json -m all | nancy sleuth
trivy fs --security-checks vuln .
```

### Requirement 7: Restrict access to cardholder data

**Implementation:**
- Role-based access control (RBAC)
- Least privilege principle
- Need-to-know basis
- Access logging

```go
// Access control
func RequirePermission(perm Permission) gin.HandlerFunc {
    return func(c *gin.Context) {
        if !hasPermission(c, perm) {
            c.JSON(403, gin.H{"error": "forbidden"})
            c.Abort()
        }
    }
}
```

### Requirement 8: Identify and authenticate access

**Implementation:**
- Unique user IDs
- Strong password policy
- Multi-factor authentication (MFA) for admin
- Account lockout after failed attempts
- Session timeout

```go
// Password requirements
const (
    MinPasswordLength = 12
    RequireUppercase  = true
    RequireLowercase  = true
    RequireNumbers    = true
    RequireSpecial    = true
    PasswordExpiry    = 90 * 24 * time.Hour
)
```

### Requirement 9: Restrict physical access

**Cloud Environment:**
- Use reputable cloud providers (AWS, GCP, Azure)
- Physical security handled by provider
- Document data center locations
- Secure workstation practices

### Requirement 10: Track and monitor all access

**Implementation:**
- Comprehensive audit logging
- Centralized log management (Datadog)
- Log retention (1 year minimum)
- Daily log review
- Alert on suspicious activity

```go
// Audit log
func LogPaymentEvent(event PaymentEvent) {
    log.WithFields(logrus.Fields{
        "event_type":  event.Type,
        "payment_id":  event.PaymentID,
        "amount":      event.Amount,
        "user_id":     event.UserID,
        "ip_address":  event.IPAddress,
        "timestamp":   time.Now().UTC(),
        "result":      event.Result,
    }).Info("payment event")
}
```

**Logged Events:**
- All payment transactions
- All refund operations
- Authentication attempts (success/failure)
- Authorization failures
- Administrative actions
- System errors

### Requirement 11: Regularly test security systems

**Implementation:**
- Quarterly vulnerability scans (required)
- Annual penetration testing (required)
- Network vulnerability scanning
- Application security testing
- Intrusion detection system (IDS)

```bash
# Automated security testing
make security-scan
make vulnerability-test
make penetration-test
```

### Requirement 12: Maintain information security policy

**Documentation:**
- Security policy document
- Acceptable use policy
- Incident response plan
- Risk assessment
- Employee security awareness training

## SAQ (Self-Assessment Questionnaire)

Our integration qualifies for **SAQ A** (Card-not-present merchants, fully outsourced):

✅ Merchant doesn't store, process, or transmit cardholder data
✅ All payment processing outsourced to PCI DSS compliant providers
✅ Payment page hosted by third party

## Provider Compliance

All integrated payment providers are PCI DSS Level 1 certified:

| Provider | Certification     | AOC Available |
| -------- | ----------------- | ------------- |
| Stripe   | PCI DSS Level 1   | ✅ Yes         |
| PayPal   | PCI DSS Level 1   | ✅ Yes         |
| VNPay    | PCI DSS Compliant | ✅ Yes         |
| ZaloPay  | PCI DSS Compliant | ✅ Yes         |

## Data Flow Security

```mermaid
graph LR
    Customer[Customer] -->|TLS 1.3| Gateway[Payment Gateway]
    Gateway -->|TLS 1.3| Provider[Payment Provider]
    Provider -->|Token| Gateway
    Gateway -->|Store Token| DB[(Encrypted DB)]
    
    style Customer fill:#90EE90
    style Provider fill:#87CEEB
    style DB fill:#FFB6C1
```

## Encryption Standards

### Data at Rest

```go
// Database encryption
DB_SSL_MODE=require
DB_SSL_CERT=/path/to/cert
DB_SSL_KEY=/path/to/key

// Field-level encryption for sensitive data
func EncryptField(data string) string {
    // AES-256-GCM encryption
    return encryptAES256GCM(data, encryptionKey)
}
```

### Data in Transit

- **TLS 1.3** required
- **HSTS** enabled
- **Certificate pinning** for critical APIs
- **Perfect Forward Secrecy** (PFS)

## Incident Response Plan

### 1. Detection
- Monitor for security alerts
- Automated anomaly detection
- 24/7 monitoring

### 2. Containment
- Isolate affected systems
- Preserve evidence
- Prevent further damage

### 3. Investigation
- Identify root cause
- Assess impact
- Document findings

### 4. Remediation
- Fix vulnerability
- Restore systems
- Update security controls

### 5. Notification
- Notify affected parties
- Report to authorities (if required)
- Update stakeholders

## Compliance Checklist

### Monthly
- [ ] Review access logs
- [ ] Update firewall rules
- [ ] Review user accounts
- [ ] Security patch updates

### Quarterly
- [ ] Vulnerability scan
- [ ] Access rights review
- [ ] Security policy review
- [ ] Backup restoration test

### Annually
- [ ] Penetration testing
- [ ] Full security audit
- [ ] Policy updates
- [ ] Employee training
- [ ] Risk assessment
- [ ] SAQ submission

## Security Measures Summary

```go
// Security headers
func SecurityHeaders() gin.HandlerFunc {
    return func(c *gin.Context) {
        c.Header("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
        c.Header("X-Content-Type-Options", "nosniff")
        c.Header("X-Frame-Options", "DENY")
        c.Header("Content-Security-Policy", "default-src 'self'")
        c.Header("Referrer-Policy", "no-referrer")
        c.Header("Permissions-Policy", "geolocation=(), microphone=(), camera=()")
        c.Next()
    }
}
```

## Testing PCI Compliance

```bash
# SSL/TLS configuration test
testssl.sh --severity HIGH https://api.example.com

# OWASP ZAP security scan
docker run -t owasp/zap2docker-stable zap-baseline.py -t https://api.example.com

# Trivy vulnerability scan
trivy image payment-gateway:latest
```

## Resources

- [PCI DSS Official Site](https://www.pcisecuritystandards.org/)
- [PCI DSS Quick Reference Guide](https://www.pcisecuritystandards.org/document_library)
- [SAQ Documents](https://www.pcisecuritystandards.org/document_library?category=saqs)
- [Stripe PCI Compliance](https://stripe.com/docs/security/guide)
- [OWASP Payment Security](https://owasp.org/www-project-payment-application-best-practices/)
