# EarendilKit — developer workflow
#
# Run `make` (or `make help`) to see the available targets.

.DEFAULT_GOAL := help

SCHEME := EarendilKit-Package
IOS_DESTINATION ?= platform=iOS Simulator,name=iPhone 16 Pro,OS=latest

# ─── Help ─────────────────────────────────────────────────────────

.PHONY: help
help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"; \
	      printf "\n\033[1mUsage\033[0m\n  make \033[36m<target>\033[0m\n\n\033[1mTargets\033[0m\n"} \
	      /^[a-zA-Z_-]+:.*?##/ { printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2 }' \
	      $(MAKEFILE_LIST)
	@echo

# ─── Build & test — SPM (macOS host) ─────────────────────────────

.PHONY: build
build: ## Build every target for the host
	swift build

.PHONY: test
test: ## Run every test for the host
	swift test

.PHONY: test-only
test-only: ## Run one test target — pass TARGET=<name>
	@if [ -z "$(TARGET)" ]; then \
	  echo "Usage: make test-only TARGET=PermissionsFoundationTests"; exit 1; \
	fi
	swift test --filter $(TARGET)

# ─── Build & test — iOS Simulator (xcodebuild) ───────────────────

.PHONY: build-ios
build-ios: ## Build for iOS Simulator
	xcodebuild build \
	  -scheme $(SCHEME) \
	  -destination "$(IOS_DESTINATION)"

.PHONY: test-ios
test-ios: ## Run every test on iOS Simulator
	xcodebuild test \
	  -scheme $(SCHEME) \
	  -destination "$(IOS_DESTINATION)"

# ─── Editor ──────────────────────────────────────────────────────

.PHONY: xcode
xcode: ## Open the package in Xcode
	xed .

# ─── Housekeeping ────────────────────────────────────────────────

.PHONY: resolve
resolve: ## Resolve Swift Package dependencies
	swift package resolve

.PHONY: clean
clean: ## Remove SPM build artifacts (.build, DerivedData)
	swift package clean
	rm -rf .build DerivedData

.PHONY: reset
reset: clean ## Deep-clean — also purge Xcode workspace + Tuist Derived
	rm -rf .swiftpm/xcode Derived

# ─── Format & lint ───────────────────────────────────────────────

.PHONY: format
format: ## Format Swift files with swift-format (in-place)
	@command -v swift-format >/dev/null 2>&1 || { \
	  echo "swift-format missing — install: brew install swift-format"; exit 1; \
	}
	swift-format format --in-place --recursive Sources Tests Package.swift

.PHONY: lint
lint: ## Lint Swift files with swift-format
	@command -v swift-format >/dev/null 2>&1 || { \
	  echo "swift-format missing — install: brew install swift-format"; exit 1; \
	}
	swift-format lint --recursive Sources Tests Package.swift

# ─── CI ──────────────────────────────────────────────────────────

.PHONY: ci
ci: lint build test ## Full CI-equivalent (lint → build → test)
