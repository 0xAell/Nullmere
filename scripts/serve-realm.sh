#!/usr/bin/env bash
# Start a loopback server. Reuse an existing world unless asked to update
# its module. Never clear a database, even on a schema conflict.
#
#   scripts/serve-realm.sh                    # server alone
#   scripts/serve-realm.sh nullmere           # create or resume
#   scripts/serve-realm.sh --update nullmere  # rebuild without resetting progress
#   scripts/serve-realm.sh --new trial-1      # fail if that name is taken
#
# SERVER defaults to http://127.0.0.1:3000. PACE defaults to 60 for a new
# realm. Updating an existing realm leaves its clock alone.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/local-realm.sh
SERVER="${SERVER:-http://127.0.0.1:3000}"
PACE="${PACE:-60}"
mode=resume
case "${1:-}" in
    --new|--update) mode="$1"; shift ;;
esac
DATABASE="${1:-}"
usage() { realm_error "usage: scripts/serve-realm.sh [[--new|--update] DATABASE]"; }
[ "$#" -le 1 ] || usage
if [ "$mode" != resume ] || [ "$#" = 1 ]; then
    [ -n "$DATABASE" ] || usage
fi
realm_address "$SERVER" "${DATABASE:-nullmere}"
number='^[1-9][0-9]{0,9}$'
[[ "$PACE" =~ $number ]] && [ "$PACE" -le 4294967295 ] || realm_error "PACE must be a positive 32-bit integer."

# Only disposable GitHub runners bootstrap tools. Keep a contributor's
# toolchain and shell configuration under their control.
export PATH="$PATH:$HOME/.cargo/bin:$HOME/.local/bin"
if [ "${GITHUB_ACTIONS:-}" = true ]; then
    command -v rustup >/dev/null || curl -fsS https://sh.rustup.rs | sh -s -- -y --profile minimal
    command -v spacetime >/dev/null || curl -fsS https://install.spacetimedb.com | sh -s -- --yes
fi

if ! realm_ping "$SERVER"; then
    command -v spacetime >/dev/null || realm_error "Install the SpacetimeDB CLI first (docs/REALM.md)."
    mkdir -p build
    echo "Starting SpacetimeDB at $SERVER..."
    nohup spacetime start --listen-addr "127.0.0.1:${SERVER##*:}" --non-interactive >build/spacetime.log 2>&1 </dev/null &
    pid=$!
    for _ in $(seq 1 60); do
        realm_ping "$SERVER" && break
        kill -0 "$pid" 2>/dev/null || break
        sleep 1
    done
    realm_ping "$SERVER" || realm_error "SpacetimeDB didn't start at $SERVER. See build/spacetime.log."
fi
[ -n "$DATABASE" ] || exit 0

existing=false
if realm_exists "$SERVER" "$DATABASE"; then
    existing=true
    case "$mode" in
        resume) echo "Resuming $SERVER/$DATABASE. Use --update to rebuild the module."; exit 0 ;;
        --new) realm_error "$SERVER/$DATABASE already exists. Choose a different name for this test." ;;
    esac
fi
for tool in spacetime cargo rustup; do
    command -v "$tool" >/dev/null || realm_error "Missing $tool. See docs/REALM.md for setup."
done

if ! rustup target list --installed | grep -qx wasm32-unknown-unknown; then
    [ "${GITHUB_ACTIONS:-}" = true ] || realm_error "Run rustup target add wasm32-unknown-unknown first."
    rustup target add wasm32-unknown-unknown
fi
echo "Building the realm's module..."
(cd realm && cargo build --locked --release --target-dir target --target wasm32-unknown-unknown)
spacetime login show --token >/dev/null 2>&1 || spacetime login --server-issued-login "$SERVER"
spacetime publish --server "$SERVER" --bin-path realm/target/wasm32-unknown-unknown/release/realm.wasm --yes --delete-data=never "$DATABASE"
if [ "$existing" = false ]; then
    spacetime call --server "$SERVER" "$DATABASE" set_pace "$PACE"
fi
echo "The realm stands at $SERVER/$DATABASE."
