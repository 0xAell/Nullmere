#!/usr/bin/env bash
# Checks the shell scripts as /bin/bash reads them (macOS's is 3.2; Linux
# has a newer one): each parses, and
# no variable runs into a non-ASCII character: bash 3.2 reads an ellipsis
# straight after a variable as part of its name. Brace the name instead.
# The Python files are parsed too, without running them, and the links
# between the Markdown files are followed.
set -euo pipefail
cd "$(dirname "$0")/.."
status=0
for script in scripts/*.sh realm/*.sh docs/*.sh Tools/*/*.sh; do
    /bin/bash -n "$script" || status=1
    if LC_ALL=C grep -nE '\$[A-Za-z_][A-Za-z0-9_]*[^ -~]' "$script"; then
        echo "error: $script: brace the variable before a non-ASCII character" >&2
        status=1
    fi
done
# Every tracked Python file parses, the Blender scripts among them, which
# nothing else here opens. compile() neither runs a file nor writes bytecode.
git ls-files -z '*.py' | python3 -c '
import sys
failed = False
for path in filter(None, sys.stdin.read().split("\0")):
    try:
        with open(path, "rb") as source:
            compile(source.read(), path, "exec")
    except (OSError, SyntaxError, ValueError) as error:
        print(f"error: {path}: {error}", file=sys.stderr)
        failed = True
sys.exit(failed)
' || status=1
# What the scripts do, against stand-ins.
scripts/test-scripts.sh || status=1
scripts/test-local-realm.sh || status=1
# The Python helpers' own checks.
python3 scripts/perf-check.py --self-test || status=1
python3 scripts/coverage.py --self-test || status=1
python3 scripts/crash-summary.py --self-test || status=1
python3 scripts/check-links.py --self-test || status=1
# The links between the Markdown files, and to their sections.
python3 scripts/check-links.py || status=1
[ "$status" = 0 ] && echo "The scripts read cleanly."
exit "$status"
