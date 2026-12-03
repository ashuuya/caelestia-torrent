#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later

set -euo pipefail

cd "$(dirname "$0")/.."

tmp=$(mktemp -d)
out="$tmp/out.log"
pid=""

cleanup() {
    rm -rf tests/run/lib
    [ -n "$pid" ] && kill "$pid" 2>/dev/null || true
    [ -n "$pid" ] && wait "$pid" 2>/dev/null || true
    rm -rf "$tmp"
}
trap cleanup EXIT

mkdir -p tests/run/lib/i18n
cp js/*.js tests/run/lib/
cp i18n/*.js tests/run/lib/i18n/

qs -p tests/run --no-color >"$out" 2>&1 &
pid=$!

for _ in $(seq 1 300); do
    grep -qE 'TESTS (PASSED|FAILED)' "$out" && break
    sleep 0.05
done

grep -E 'FAIL |TESTS ' "$out" || {
    echo "no test output:"
    cat "$out"
    exit 1
}
grep -q 'TESTS PASSED' "$out"
echo "ALL SUITES PASSED"
