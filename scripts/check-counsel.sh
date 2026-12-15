#!/usr/bin/env bash
# Ask the real on-device model one question on a stand-in realm.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ "$#" -ne 0 ]; then
    echo "usage: scripts/check-counsel.sh" >&2
    exit 2
fi
if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != arm64 ]; then
    echo "error: counsel needs a Mac with Apple silicon and Apple Intelligence enabled." >&2
    exit 1
fi

mkdir -p build
log=build/counsel.log
{
    os="$(sw_vers -productVersion)"
    echo "On-device counsel, macOS $os, $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    if [ "${os%%.*}" -lt 26 ]; then
        echo "error: counsel needs macOS 26 or later." >&2
        exit 1
    fi
    if ! xcodebuild -version; then
        echo "error: select a full Xcode 26 or later using DEVELOPER_DIR. Command Line Tools alone lack the model macros." >&2
        exit 1
    fi
    NULLMERE_CHECK_COUNSEL=1 swift test --filter 'LiveGameTests.testOnDeviceCommanderCounsel'
} 2>&1 | tee "$log"

# SwiftPM may exit successfully with no matching tests or a skipped test.
if ! grep -q '^Counsel commander: ' "$log"; then
    echo "error: no commander reply recorded. Check that the on-device test ran in $log." >&2
    exit 1
fi
echo "On-device counsel passed. Transcript in $log."
