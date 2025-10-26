# Test Plan

## Test Objectives

1. Verify all functional requirements are met
2. Ensure system stability and reliability
3. Validate security measures
4. Confirm performance meets requirements
5. Verify integration with all payment providers
6. Ensure error handling is robust

## Test Scope

### In Scope
- Unit testing (all layers)
- Integration testing (database, providers)
- API testing (all endpoints)
- Security testing (authentication, authorization)
- Performance testing (load, stress)
- Provider integration testing

### Out of Scope
- UI testing (no frontend)
- Mobile app testing
- Browser compatibility
- Third-party provider internal testing

## Test Environments

| Environment | Purpose | URL | Database |
|------------|---------|-----|----------|
| Local | Development | localhost:8080 | Local PostgreSQL |
| SIT | System Integration | sit.example.com | SIT PostgreSQL |
| UAT | User Acceptance | uat.example.com | UAT PostgreSQL |
| NFT | Performance Testing | nft.example.com | NFT PostgreSQL |
| Production | Live | api.example.com | Prod PostgreSQL (read-only for tests) |

## Test Cases

### 1. Payment Creation Tests

#### TC-001: Create Payment - Success
**Objective:** Verify payment creation with valid data

**Preconditions:**
- Valid API key
- Payment provider available

**Test Steps:**
1. Send POST request to `/api/v1/payments`
2. Include valid payment data
3. Verify response status 201
4. Verify payment ID returned
5. Verify payment status is "pending"

**Expected Result:** Payment created successfully

**Test Data:**
```json
{
  "amount": 10000,
  "currency": "VND",
  "provider": "vnpay",
  "customer": {
    "email": "test@example.com"
  }
}
```

#### TC-002: Create Payment - Invalid Amount
**Objective:** Verify validation for invalid amount

**Test Steps:**
1. Send POST with negative amount
2. Verify response status 400
3. Verify error message includes "amount"

**Expected Result:** Request rejected with validation error

#### TC-003: Create Payment - Idempotency
**Objective:** Verify idempotency key prevents duplicates

**Test Steps:**
1. Send POST with idempotency key
2. Send same request again
3. Verify second request returns same payment
4. Verify only one payment created

**Expected Result:** Idempotency maintained

### 2. Refund Tests

#### TC-010: Create Refund - Full Amount
**Objective:** Verify full refund creation

**Preconditions:**
- Completed payment exists

**Test Steps:**
1. Send POST to `/api/v1/refunds`
2. Include payment_id and full amount
3. Verify response status 201
4. Verify refund created

**Expected Result:** Refund processed successfully

#### TC-011: Create Refund - Exceeds Amount
**Objective:** Verify refund cannot exceed payment amount

**Test Steps:**
1. Send POST with amount > payment amount
2. Verify response status 400
3. Verify error message

**Expected Result:** Request rejected

### 3. Webhook Tests

#### TC-020: Stripe Webhook - Valid Signature
**Objective:** Verify Stripe webhook signature validation

**Test Steps:**
1. Send POST to `/api/v1/webhooks/stripe`
2. Include valid signature header
3. Verify response status 200
4. Verify payment status updated

**Expected Result:** Webhook processed

#### TC-021: Stripe Webhook - Invalid Signature
**Objective:** Verify invalid signature rejected

**Test Steps:**
1. Send POST with invalid signature
2. Verify response status 400
3. Verify payment NOT updated

**Expected Result:** Webhook rejected

### 4. Authentication Tests

#### TC-030: Valid API Key
**Objective:** Verify authentication with valid key

**Test Steps:**
1. Send request with valid API key
2. Verify response status 200 or 201
3. Verify request processed

**Expected Result:** Request authenticated

#### TC-031: Missing API Key
**Objective:** Verify missing key rejected

**Test Steps:**
1. Send request without Authorization header
2. Verify response status 401
3. Verify error message

**Expected Result:** Request rejected

#### TC-032: Invalid API Key
**Objective:** Verify invalid key rejected

**Test Steps:**
1. Send request with invalid API key
2. Verify response status 401
3. Verify error message

**Expected Result:** Request rejected

### 5. Provider Integration Tests

#### TC-040: Stripe Payment Flow
**Objective:** Complete Stripe payment end-to-end

**Test Steps:**
1. Create payment with provider="stripe"
2. Verify PaymentIntent created
3. Simulate webhook callback
4. Verify payment status updated
5. Create refund
6. Verify refund processed

**Expected Result:** Complete flow successful

#### TC-041: VNPay Payment Flow
**Objective:** Complete VNPay payment end-to-end

**Test Steps:**
1. Create payment with provider="vnpay"
2. Verify payment URL generated
3. Verify HMAC signature correct
4. Simulate IPN callback
5. Verify signature validation
6. Verify payment status updated

**Expected Result:** Complete flow successful

### 6. Performance Tests

#### TC-050: Load Test - Payment Creation
**Objective:** Verify system handles expected load

**Test Configuration:**
- Virtual users: 100
- Duration: 5 minutes
- Ramp-up: 30 seconds

**Success Criteria:**
- 95th percentile response time < 500ms
- Error rate < 1%
- Throughput > 100 req/s

#### TC-051: Stress Test - Peak Load
**Objective:** Identify system breaking point

**Test Configuration:**
- Virtual users: Start 100, increase to 1000
- Duration: 10 minutes
- Ramp-up: 2 minutes

**Success Criteria:**
- System remains stable
- Graceful degradation
- No data loss

### 7. Security Tests

#### TC-060: SQL Injection
**Objective:** Verify SQL injection protection

**Test Steps:**
1. Send requests with SQL injection payloads
2. Verify requests rejected or safely handled
3. Verify no data corruption

**Expected Result:** System protected

#### TC-061: XSS Attack
**Objective:** Verify XSS protection

**Test Steps:**
1. Send requests with XSS payloads
2. Verify proper encoding in responses
3. Verify no script execution

**Expected Result:** System protected

#### TC-062: Rate Limiting
**Objective:** Verify rate limiting enforcement

**Test Steps:**
1. Send > 100 requests in 1 minute
2. Verify some requests return 429
3. Verify rate limit headers present
4. Wait for reset
5. Verify requests succeed again

**Expected Result:** Rate limiting enforced

### 8. Error Handling Tests

#### TC-070: Database Connection Failure
**Objective:** Verify graceful handling of DB failure

**Test Steps:**
1. Stop database
2. Send payment request
3. Verify appropriate error returned
4. Verify service remains operational
5. Restart database
6. Verify service recovers

**Expected Result:** Graceful degradation

#### TC-071: Provider API Failure
**Objective:** Verify handling of provider downtime

**Test Steps:**
1. Mock provider failure
2. Send payment request
3. Verify appropriate error
4. Verify retry logic (if applicable)
5. Verify fallback behavior

**Expected Result:** Error handled appropriately

## Test Execution Schedule

| Phase | Duration | Focus | Environment |
|-------|----------|-------|-------------|
| Unit Testing | Ongoing | All components | Local |
| Integration Testing | Week 1 | Database, Providers | SIT |
| API Testing | Week 2 | All endpoints | SIT |
| Security Testing | Week 3 | Auth, injection, etc | UAT |
| Performance Testing | Week 4 | Load, stress | NFT |
| UAT | Week 5 | Business scenarios | UAT |
| Regression | Week 6 | All tests | SIT |

## Test Automation

### Tools
- **Unit Tests**: Go test framework
- **API Tests**: Go httptest, Postman/Newman
- **Load Tests**: k6, vegeta
- **Security Tests**: OWASP ZAP, gosec
- **CI/CD**: GitHub Actions

### Automation Coverage
- Unit tests: 100% automated
- Integration tests: 90% automated
- API tests: 85% automated
- Performance tests: 100% automated
- Security tests: 70% automated

## Test Data Management

### Test Accounts
- Create dedicated test accounts for each provider
- Use test API keys (never production)
- Maintain test database separate from production

### Test Payment Credentials
- Use provider test cards
- Document all test credentials
- Rotate test keys regularly

## Defect Management

### Severity Levels

| Level | Description | Example | Response Time |
|-------|-------------|---------|---------------|
| Critical | System down | Payment processing broken | 1 hour |
| High | Major feature broken | Refunds not working | 4 hours |
| Medium | Feature partially broken | Webhook delay | 1 day |
| Low | Minor issue | Typo in error message | 1 week |

### Defect Workflow
1. Defect identified
2. Log in issue tracker
3. Assign to developer
4. Fix implemented
5. Code review
6. QA verification
7. Close defect

## Entry & Exit Criteria

### Entry Criteria
- Code complete
- Unit tests passing
- Test environment available
- Test data prepared
- Documentation complete

### Exit Criteria
- All planned tests executed
- No critical/high defects open
- Code coverage > 80%
- Performance criteria met
- Security scan passed
- Stakeholder approval

## Test Metrics

### Track
- Test case execution rate
- Pass/fail rate
- Defect density
- Code coverage
- Performance benchmarks
- Test automation coverage

### Report Weekly
- Test progress report
- Defect summary
- Risk assessment
- Blockers and issues

## Risks and Mitigation

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| Provider API unavailable | High | Medium | Use mock providers for testing |
| Database performance | Medium | Low | Load test early, optimize queries |
| Integration issues | High | Medium | Start integration testing early |
| Environment instability | Medium | Medium | Automate environment setup |

## Resources

### Team
- 2 Developers (unit testing)
- 1 QA Engineer (test execution)
- 1 DevOps Engineer (environment setup)
- 1 Security Analyst (security testing)

### Tools
- Go 1.23+
- PostgreSQL 15
- Docker & Docker Compose
- k6 (load testing)
- OWASP ZAP (security)
- Postman (API testing)

## Sign-off

| Role | Name | Signature | Date |
|------|------|-----------|------|
| QA Lead | | | |
| Dev Lead | | | |
| Product Owner | | | |

