.PHONY: build help run today agent-check doctor dev play check test check-shader app smoke smoke-realm smoke-menu clean

build: ## Build the Swift package (the default target)
	swift build

# Lists every target that carries a "##" description.
help: ## List the available targets
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "  %-14s %s\n", $$1, $$2 }' Makefile

run: ## Launch the Mac client with its default realm
	swift run NullmereLauncher

doctor: ## Check installed tools without starting a server
	@scripts/doctor.sh

# Create once, resume on subsequent launches. Keep the two endpoints in sync.
dev: doctor ## Publish or resume a local realm, then launch the Mac client
	scripts/serve-realm.sh "$${DATABASE:-nullmere}"
	$(MAKE) play

play: ## Launch the Mac client against SERVER and DATABASE
	NULLMERE_REALM="$${SERVER:-http://127.0.0.1:3000}/$${DATABASE:-nullmere}" swift run NullmereLauncher

# Read-only. Pass explicit capabilities with the CLI in AGENTS.md.
today: ## Show an eligible task from the development board
	@python3 -I agents/daily.py today

agent-check: ## Validate the development board and its tooling
	@python3 -I agents/daily.py check
	@python3 -I agents/test_daily.py

# Fast checks for contributors. No server or Xcode required.
check: agent-check ## Run the board, script and Rust checks (no Xcode needed)
	scripts/check-scripts.sh
	cargo test --manifest-path realm/Cargo.toml --locked --quiet

test: ## Run the Swift package tests
	swift test

check-shader: ## Compile the Metal shaders offline to surface errors
	scripts/check-shader.sh

app: ## Build the Mac app bundle into build/
	scripts/build-app.sh

smoke: app ## Build the app bundle and check that it starts
	scripts/smoke-test-app.sh

# Needs a SpacetimeDB server running on this Mac (docs/DEVELOPING.md).
smoke-realm: build ## Smoke-test the client on a running SpacetimeDB server
	scripts/smoke-test-rebuilt.sh

smoke-menu: build ## Smoke-test the launcher menu and its screens
	scripts/smoke-test-launcher-menu.sh

clean: ## Remove .build and build
	rm -rf .build build
