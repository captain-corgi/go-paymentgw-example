.PHONY: help build run test coverage lint mocks clean migrate-up migrate-down docker-build docker-up docker-down

# Default target
.DEFAULT_GOAL := help

# Variables
APP_NAME=payment-gateway
SERVER_BIN=./bin/server
MIGRATE_BIN=./bin/migrate
COVERAGE_FILE=coverage.out
COVERAGE_HTML=coverage.html

## help: Display this help message
help:
	@echo "Available targets:"
	@echo "  build          - Build server and migration binaries"
	@echo "  run            - Run the server"
	@echo "  test           - Run all tests"
	@echo "  test-unit      - Run unit tests only"
	@echo "  test-integration - Run integration tests"
	@echo "  coverage       - Generate test coverage report"
	@echo "  lint           - Run linter"
	@echo "  fmt            - Format code"
	@echo "  mocks          - Generate mocks using mockgen"
	@echo "  migrate-up     - Run database migrations"
	@echo "  migrate-down   - Rollback last migration"
	@echo "  docker-build   - Build Docker images"
	@echo "  docker-up      - Start Docker Compose services"
	@echo "  docker-down    - Stop Docker Compose services"
	@echo "  clean          - Clean build artifacts"

## build: Build server and migration binaries
build:
	@echo "Building binaries..."
	@mkdir -p bin
	@go build -o $(SERVER_BIN) ./cmd/server
	@go build -o $(MIGRATE_BIN) ./cmd/migrate
	@echo "Build complete: $(SERVER_BIN), $(MIGRATE_BIN)"

## run: Run the server
run:
	@echo "Starting server..."
	@go run ./cmd/server/main.go

## test: Run all tests
test:
	@echo "Running all tests..."
	@go test -v -race -coverprofile=$(COVERAGE_FILE) ./...

## test-unit: Run unit tests only
test-unit:
	@echo "Running unit tests..."
	@go test -v -race -short -coverprofile=$(COVERAGE_FILE) ./...

## test-integration: Run integration tests
test-integration:
	@echo "Running integration tests..."
	@go test -v -race -run Integration ./...

## coverage: Generate test coverage report
coverage: test
	@echo "Generating coverage report..."
	@go tool cover -html=$(COVERAGE_FILE) -o $(COVERAGE_HTML)
	@go tool cover -func=$(COVERAGE_FILE) | grep total
	@echo "Coverage report generated: $(COVERAGE_HTML)"

## lint: Run linter
lint:
	@echo "Running linter..."
	@if command -v golangci-lint > /dev/null; then \
		golangci-lint run ./...; \
	else \
		echo "golangci-lint not installed. Install: https://golangci-lint.run/usage/install/"; \
	fi

## fmt: Format code
fmt:
	@echo "Formatting code..."
	@gofmt -s -w .
	@go mod tidy

## mocks: Generate mocks using mockgen
mocks:
	@echo "Generating mocks..."
	@go generate ./...
	@echo "Mocks generated successfully"

## migrate-up: Run database migrations
migrate-up:
	@echo "Running migrations..."
	@go run ./cmd/migrate/main.go up

## migrate-down: Rollback last migration
migrate-down:
	@echo "Rolling back migration..."
	@go run ./cmd/migrate/main.go down 1

## docker-build: Build Docker images
docker-build:
	@echo "Building Docker images..."
	@docker-compose build

## docker-up: Start Docker Compose services
docker-up:
	@echo "Starting Docker Compose services..."
	@docker-compose up -d
	@echo "Services started. API available at http://localhost:8080"

## docker-down: Stop Docker Compose services
docker-down:
	@echo "Stopping Docker Compose services..."
	@docker-compose down

## docker-logs: View Docker logs
docker-logs:
	@docker-compose logs -f

## clean: Clean build artifacts
clean:
	@echo "Cleaning..."
	@rm -rf bin/
	@rm -rf $(COVERAGE_FILE) $(COVERAGE_HTML)
	@rm -rf tmp/
	@go clean -testcache
	@echo "Clean complete"

## install-tools: Install development tools
install-tools:
	@echo "Installing development tools..."
	@go install go.uber.org/mock/mockgen@latest
	@go install github.com/golangci/golangci-lint/cmd/golangci-lint@latest
	@echo "Tools installed"

## deps: Download dependencies
deps:
	@echo "Downloading dependencies..."
	@go mod download
	@go mod tidy

## verify: Verify dependencies
verify:
	@echo "Verifying dependencies..."
	@go mod verify

