#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "=== TOC Check ==="
python3 tools/check_toc.py addon/KCDM.toc

echo ""
echo "=== Luacheck ==="
luacheck --config .luacheckrc addon

echo ""
echo "=== Secret-Safe Verification ==="
bash tools/verify-secret-safe.sh

echo ""
echo "=== Busted Tests ==="
busted tests/

if [ "${RUN_WOWLESS:-false}" = "true" ]; then
    echo ""
    echo "=== Wowless Integration Tests ==="
    if [ -x "tests/wowless/run-wowless-local.sh" ]; then
        tests/wowless/run-wowless-local.sh "$@"
    elif [ -x "tests/wowless/run-wowless.sh" ]; then
        tests/wowless/run-wowless.sh "$@"
    else
        echo "Wowless runner not found or not executable"
        exit 1
    fi
fi

echo ""
echo "=== All checks passed ==="
