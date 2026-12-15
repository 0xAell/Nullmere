.PHONY: build run doctor dev play check test check-shader app smoke smoke-realm smoke-menu clean

build:
	swift build

run:
	swift run NullmereLauncher

doctor:
	@scripts/doctor.sh

# Create once, resume on subsequent launches. Keep the two endpoints in sync.
dev: doctor
	scripts/serve-realm.sh "$${DATABASE:-nullmere}"
	$(MAKE) play

play:
	NULLMERE_REALM="$${SERVER:-http://127.0.0.1:3000}/$${DATABASE:-nullmere}" swift run NullmereLauncher

# Fast checks for contributors. No server or Xcode required.
check:
	scripts/check-scripts.sh
	cargo test --manifest-path realm/Cargo.toml --locked --quiet

test:
	swift test

check-shader:
	scripts/check-shader.sh

app:
	scripts/build-app.sh

smoke: app
	scripts/smoke-test-app.sh

# Needs a SpacetimeDB server running on this Mac (docs/DEVELOPING.md).
smoke-realm: build
	scripts/smoke-test-rebuilt.sh

smoke-menu: build
	scripts/smoke-test-launcher-menu.sh

clean:
	rm -rf .build build
