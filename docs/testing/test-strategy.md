# Test Strategy

## Testing Approach

The Payment Gateway follows Test-Driven Development (TDD) with comprehensive unit test coverage using table-driven tests and mocks.

## Test Pyramid

```mermaid
graph TB
    E2E[End-to-End Tests<br/>5%<br/>Full system integration]
    Integration[Integration Tests<br/>15%<br/>Database, External APIs]
    Unit[Unit Tests<br/>80%<br/>Business logic, use cases]
    
    Unit --> Integration
    Integration --> E2E
    
    style Unit fill:#4caf50
    style Integration fill:#ff9800
    style E2E fill:#f44336
```

## Test Levels

### 1. Unit Tests (80%)

**Target**: 100% coverage for business logic

**Framework**: `go test`, `testify`, `go.uber.org/mock`

**Approach**: Table-driven tests with mocked dependencies

**Example**:
```go
func TestPaymentService_CreatePayment(t *testing.T) {
    tests := []struct {
        name          string
        input         CreatePaymentInput
        setupMocks    func(*MockRepository, *MockProvider)
        expected      *Payment
        expectedError error
    }{
        {
            name: "successful payment creation",
            input: CreatePaymentInput{
                Amount:   10000,
                Currency: "VND",
                Provider: "vnpay",
            },
            setupMocks: func(repo *MockRepository, provider *MockProvider) {
                repo.EXPECT().Save(gomock.Any()).Return(nil)
                provider.EXPECT().Charge(gomock.Any()).Return(&ChargeResult{}, nil)
            },
            expected:      &Payment{Status: "succeeded"},
            expectedError: nil,
        },
        // More test cases...
    }
    
    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            // Test implementation
        })
    }
}
```

### 2. Integration Tests (15%)

**Target**: Test interactions with external systems

**Scope**:
- Database operations (use test database)
- Provider API calls (use sandbox/test mode)

**Example**:
```go
func TestPaymentRepository_Integration(t *testing.T) {
    if testing.Short() {
        t.Skip("skipping integration test")
    }
    
    // Setup test database
    db := setupTestDB(t)
    defer cleanupTestDB(t, db)
    
    repo := NewPaymentRepository(db)
    
    // Test database operations
    payment := &Payment{...}
    err := repo.Save(payment)
    assert.NoError(t, err)
    
    retrieved, err := repo.FindByID(payment.ID)
    assert.NoError(t, err)
    assert.Equal(t, payment.ID, retrieved.ID)
}
```

### 3. End-to-End Tests (5%)

**Target**: Verify complete user flows

**Scope**:
- Payment creation → processing → webhook
- Refund flow
- Error scenarios

## Mock Generation Strategy

### Using gomock

**Generate mocks**:
```bash
# Add go:generate comments in interface files
//go:generate mockgen -destination=mocks/mock_payment_repository.go -package=mocks . PaymentRepository

# Run generation
go generate ./...
```

**Mock location**: `<package>/mocks/`

**Example**:
```
internal/domain/repository/
├── payment_repository.go (interface)
├── payment_repository_test.go
└── mocks/
    └── mock_payment_repository.go (generated)
```

## Test Coverage

### Coverage Goals

| Layer          | Target | Measurement                        |
| -------------- | ------ | ---------------------------------- |
| Domain         | 100%   | Pure logic, no external deps       |
| Application    | 100%   | Use case orchestration             |
| Infrastructure | 80%    | Database, provider implementations |
| Interface      | 90%    | HTTP handlers                      |

### Running Coverage

```bash
# Run tests with coverage
go test ./... -coverprofile=coverage.out

# View coverage report
go tool cover -html=coverage.out

# Check coverage threshold
go test ./... -coverprofile=coverage.out && \
  go tool cover -func=coverage.out | grep total | \
  awk '{print $3}' | sed 's/%//' | \
  awk '{if ($1 < 80) exit 1}'
```

## Table-Driven Test Pattern

```go
func TestFunction(t *testing.T) {
    tests := []struct {
        name    string        // Test case name
        input   InputType     // Input parameters
        want    OutputType    // Expected output
        wantErr bool          // Expect error?
        setup   func()        // Setup function
        cleanup func()        // Cleanup function
    }{
        {
            name: "success case",
            input: InputType{...},
            want: OutputType{...},
            wantErr: false,
        },
        {
            name: "error case",
            input: InputType{...},
            wantErr: true,
        },
    }
    
    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            if tt.setup != nil {
                tt.setup()
            }
            if tt.cleanup != nil {
                defer tt.cleanup()
            }
            
            got, err := Function(tt.input)
            
            if tt.wantErr {
                assert.Error(t, err)
                return
            }
            
            assert.NoError(t, err)
            assert.Equal(t, tt.want, got)
        })
    }
}
```

## Test Organization

### Directory Structure

```
internal/application/payment/
├── service.go
├── service_test.go
└── mocks/
    ├── mock_repository.go
    └── mock_provider.go
```

### Naming Conventions

- Test files: `*_test.go`
- Test functions: `Test<FunctionName>`
- Table tests: `Test<FunctionName>_<Scenario>`
- Benchmarks: `Benchmark<FunctionName>`

## CI/CD Integration

### GitHub Actions Example

```yaml
name: Test

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    
    services:
      postgres:
        image: postgres:15
        env:
          POSTGRES_PASSWORD: postgres
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
    
    steps:
      - uses: actions/checkout@v3
      
      - uses: actions/setup-go@v4
        with:
          go-version: '1.23'
      
      - name: Run tests
        run: go test -v -race -coverprofile=coverage.out ./...
      
      - name: Check coverage
        run: |
          go tool cover -func=coverage.out
          go tool cover -func=coverage.out | grep total | awk '{print $3}'
      
      - name: Upload coverage
        uses: codecov/codecov-action@v3
        with:
          file: ./coverage.out
```

## Test Data Management

### Test Fixtures

```go
// testdata/fixtures.go
package testdata

func ValidPayment() *Payment {
    return &Payment{
        ID:       "pay_test_123",
        Amount:   10000,
        Currency: "VND",
        Status:   "pending",
    }
}

func InvalidPayment() *Payment {
    return &Payment{
        Amount: -100, // Invalid amount
    }
}
```

### Database Seeding

```go
func SeedTestData(db *sql.DB) error {
    fixtures := []string{
        "INSERT INTO customers ...",
        "INSERT INTO payments ...",
    }
    
    for _, fixture := range fixtures {
        if _, err := db.Exec(fixture); err != nil {
            return err
        }
    }
    return nil
}
```

## Performance Testing

### Benchmark Tests

```go
func BenchmarkPaymentCreation(b *testing.B) {
    service := setupService()
    
    b.ResetTimer()
    for i := 0; i < b.N; i++ {
        service.CreatePayment(context.Background(), validInput)
    }
}
```

### Load Testing

Use tools like `k6` or `vegeta` for load testing:

```javascript
// k6 script
import http from 'k6/http';

export let options = {
    vus: 100,
    duration: '30s',
};

export default function() {
    http.post('http://localhost:8080/api/v1/payments', payload);
}
```

## Testing Best Practices

1. **Isolation**: Each test should be independent
2. **Repeatability**: Tests should produce same results
3. **Fast Execution**: Unit tests should run quickly (< 1s)
4. **Clear Names**: Test names should describe what is being tested
5. **Arrange-Act-Assert**: Follow AAA pattern
6. **Mock External Dependencies**: Don't call real APIs in unit tests
7. **Test Edge Cases**: Include boundary conditions
8. **Error Testing**: Test error scenarios
9. **Race Detection**: Run tests with `-race` flag
10. **Coverage**: Aim for high coverage, but focus on quality

## Continuous Improvement

- Review test failures regularly
- Refactor tests when refactoring code
- Add tests for bug fixes
- Monitor test execution time
- Update mocks when interfaces change

