#!/usr/bin/env bash
# Shared by the local launcher and the two throwaway realm checks.
# No login, installation, publishing or writes just by sourcing this file.

realm_error() { echo "error: $*" >&2; exit 1; }

realm_address() {
    local pattern='^http://(127\.0\.0\.1|localhost):([1-9][0-9]{0,4})$'
    [[ "$1" =~ $pattern ]] && [ "${BASH_REMATCH[2]}" -le 65535 ] ||
        realm_error "Use a local server such as http://127.0.0.1:3000."
    local name='^[a-z0-9]+(-[a-z0-9]+)*$'
    [[ "$2" =~ $name ]] || realm_error "Use a database name like nullmere or nullmere-test."
}

realm_ping() {
    curl --noproxy '*' -fs --max-time 3 -o /dev/null "$1/v1/ping"
}

# A timeout, a proxy or a server error is never evidence of an unused name.
realm_exists() {
    local code
    code="$(curl --noproxy '*' -sS --max-time 5 -o /dev/null -w '%{http_code}' "$1/v1/database/$2/identity")" ||
        realm_error "Couldn't check $1/$2."
    case "$code" in
        200) return 0 ;;
        404) return 1 ;;
        *) realm_error "Couldn't check $1/$2 (HTTP $code)." ;;
    esac
}

realm_require_new() {
    if realm_exists "$1" "$2"; then
        realm_error "$1/$2 already exists. Choose a different name for this test."
    fi
}
