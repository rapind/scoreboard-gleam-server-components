#!/usr/bin/env bash
# Architecture guard: fail if forbidden protocol/client-TEA concepts appear
# in source or test code. Run from the repo root.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FAILED=0

# Directories to scan: source + test, not generated, not deps, not docs.
SCAN_DIRS=(
  "$ROOT/server/src"
  "$ROOT/server/test"
  "$ROOT/client/src"
  "$ROOT/client/test"
  "$ROOT/shared"
)

EXISTING_DIRS=()
for dir in "${SCAN_DIRS[@]}"; do
  if [ -d "$dir" ]; then
    EXISTING_DIRS+=("$dir")
  fi
done

RG_ARGS=(
  --glob "*.gleam"
  --glob "*.erl"
  --glob "*.mjs"
  --glob "!**/generated/**"
  --glob "!**/build/**"
  --glob "!**/node_modules/**"
)

PATTERNS=(
  '\bToServer\b'
  '\bToClient\b'
  '\bterm_to_binary\b'
  '\bbinary_to_term\b'
  '\bETF\b'
  'External Term Format'
)

# Only flag import or module-level usage to avoid matching "codec" in prose.
CODEC_PATTERN='^(import|use|pub (fn|type)).*codec'

# Client TEA means the JavaScript target defining a browser Lustre app.
CLIENT_TEA_PATTERN='import lustre/(application|simple)|\blustre\.(application|simple|component)\s*\('

for pattern in "${PATTERNS[@]}"; do
  matches=$(rg -n "${RG_ARGS[@]}" -- "$pattern" "${EXISTING_DIRS[@]}" || true)
  if [ -n "$matches" ]; then
    echo "FAIL: '$pattern' found"
    echo "$matches"
    FAILED=1
  fi
done

matches=$(rg -n "${RG_ARGS[@]}" -- "$CODEC_PATTERN" "${EXISTING_DIRS[@]}" || true)
if [ -n "$matches" ]; then
  echo "FAIL: codec import/definition found"
  echo "$matches"
  FAILED=1
fi

CLIENT_DIRS=()
for dir in "$ROOT/client/src" "$ROOT/client/test"; do
  if [ -d "$dir" ]; then
    CLIENT_DIRS+=("$dir")
  fi
done

if [ "${#CLIENT_DIRS[@]}" -gt 0 ]; then
  matches=$(rg -n "${RG_ARGS[@]}" -- "$CLIENT_TEA_PATTERN" "${CLIENT_DIRS[@]}" || true)
  if [ -n "$matches" ]; then
    echo "FAIL: client TEA pattern found"
    echo "$matches"
    FAILED=1
  fi
fi

if [ "$FAILED" -eq 1 ]; then
  echo ""
  echo "Architecture guard FAILED: forbidden protocol concepts detected."
  echo "See docs/lustre-server-components-for-agents.md for allowed patterns."
  exit 1
fi

echo "Architecture guard PASSED"
exit 0
