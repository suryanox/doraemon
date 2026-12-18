.DEFAULT_GOAL := run

.PHONY: run install-ios test lint clean help

run: ## Select an iOS Simulator, build Doraemon, boot, install, and launch
	@./scripts/run-simulator.sh

install-ios: ## Download and install the iOS Simulator platform runtime
	@xcodebuild -downloadPlatform iOS

test: ## Run DoraemonCore unit tests
	@swift test --package-path DoraemonCore

lint: ## Run SwiftLint across all Swift sources
	@swiftlint lint --quiet DoraemonCore DoraemonApp DoraemonControls DoraemonShare DoraemonPolish

clean: ## Remove local build artifacts
	@rm -rf .build DoraemonCore/.build

help: ## Show available targets
	@awk 'BEGIN {FS = ":.*##"; printf "Usage:\n  make [target]\n\nTargets:\n"} /^[a-zA-Z_-]+:.*?##/ { printf "  %-8s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)
