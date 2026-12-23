#!/usr/bin/env bash
# Check the local development setup without starting a server or installing tools.
set -eu
export PATH="$PATH:$HOME/.cargo/bin:$HOME/.local/bin"
failures=0
check() {
    if "$@" >/dev/null 2>&1; then
        printf '  ok   %s\n' "$item"
    else
        printf '  fix  %s — %s\n' "$item" "$help"
        failures=$((failures + 1))
    fi
}

if [ "$(uname -s)" = Darwin ]; then
    item="Apple silicon" help="Run the native client on an arm64 Mac." check test "$(uname -m)" = arm64
    os=$(sw_vers -productVersion)
    item="macOS 26 or later" help="Installed version is $os." check test "${os%%.*}" -ge 26
    xcode=$(xcodebuild -version 2>/dev/null | awk '/^Xcode /{print int($2)}')
    item="Full Xcode 26 or later" help="Set DEVELOPER_DIR to your Xcode.app/Contents/Developer." check test "${xcode:-0}" -ge 26
    echo "  note Check Apple Intelligence in System Settings before pressing Play."
else
    echo "Checking the realm only. The native game requires an Apple silicon Mac."
fi

item="Rust and Cargo" help="Install Rust from https://rustup.rs/." check cargo --version
has_wasm() { rustup target list --installed | grep -qx wasm32-unknown-unknown; }
item="Rust WebAssembly target" help="Run rustup target add wasm32-unknown-unknown." check has_wasm
item="SpacetimeDB CLI" help="Install SpacetimeDB 2.x. See docs/REALM.md." check command -v spacetime
# The local realm publishes with --delete-data=never, so an update can never
# clear a saved world. A CLI without that value fails only after the build.
keeps_data() { spacetime publish --help | grep -A 8 -e '--delete-data' | grep -qw never; }
if command -v spacetime >/dev/null; then
    item="SpacetimeDB CLI keeps saved worlds" help="Run spacetime version upgrade; publish needs --delete-data=never." check keeps_data
fi
item="curl" help="Install curl or add it to PATH." check command -v curl
item="Python 3 for the playthrough" help="Install Python 3 or add it to PATH." check command -v python3

if [ "$failures" -ne 0 ]; then
    echo "Resolve the $failures setup issue(s) above, then run make doctor again." >&2
    exit 1
fi
echo "Development tools found."
