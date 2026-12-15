#!/usr/bin/env bash
# Exercise both paths of the documented quickstart with no server or accounts.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/scripts" "$work/realm"
cp scripts/{local-realm,serve-realm}.sh "$work/scripts/"
cd "$work"
export HOME="$work" PATH="$work/bin:$PATH" GITHUB_ACTIONS=false
export SERVER=http://127.0.0.1:3400 PACE=11
unset DB_STATUS
cat > bin/curl <<'SH'
#!/usr/bin/env bash
case "${!#}" in
    "$SERVER/v1/ping") exit 0 ;;
    "$SERVER/v1/database/"*/identity) echo "${DB_STATUS:-404}" ;;
    *) echo "unexpected network request" >&2; exit 1 ;;
esac
SH
cat > bin/rustup <<'SH'
#!/usr/bin/env bash
[ "$*" = "target list --installed" ] && echo wasm32-unknown-unknown
SH
cat > bin/cargo <<'SH'
#!/usr/bin/env bash
echo "$*" >> "$HOME/calls"
SH
cat > bin/spacetime <<'SH'
#!/usr/bin/env bash
echo "$*" >> "$HOME/calls"
case "$1" in
    login|call) exit 0 ;;
    publish) exit "${PUBLISH_STATUS:-0}" ;;
    *) exit 1 ;;
esac
SH
chmod +x bin/*
serve() { /bin/bash scripts/serve-realm.sh "$@" >output 2>&1; }
reject() {
    if serve "$@"; then
        echo "error: unexpectedly accepted $*" >&2
        exit 1
    fi
}

serve
DB_STATUS=200 serve nullmere
DB_STATUS=200 reject --new nullmere
DB_STATUS=500 reject nullmere
SERVER=https://maincloud.spacetimedb.com reject nullmere
SERVER=http://localhost:65536 reject nullmere
PACE=0 reject nullmere
PACE=4294967296 reject nullmere
reject --update
reject --delete-data
reject 'not a database'
reject nullmere extra
[ ! -f calls ] || { echo "Unexpected CLI call during validation or resume" >&2; exit 1; }

serve --new nullmere
grep -q '^build --locked --release --target-dir target --target wasm32-unknown-unknown$' calls
grep -q "^publish --server $SERVER .* --delete-data=never nullmere$" calls
grep -q "^call --server $SERVER nullmere set_pace 11$" calls

: >calls
DB_STATUS=200 serve --update nullmere
grep -q '^publish .* --delete-data=never nullmere$' calls
! grep -q '^call ' calls || exit 1

: >calls
PUBLISH_STATUS=1 reject nullmere
[ "$(grep -c '^publish ' calls)" = 1 ]
! grep -q '^call ' calls || exit 1
echo "ok: local setup preserves saved realms and stops on publish failure"
