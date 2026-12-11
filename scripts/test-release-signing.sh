#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
openssl genpkey -algorithm Ed25519 -out "$TMP/untrusted.pem" >/dev/null 2>&1
if bash "$ROOT/scripts/check-release-signing-key.sh" "$TMP/untrusted.pem" > "$TMP/log" 2>&1; then
  echo "release-security: untrusted signing key accepted" >&2
  exit 1
fi
grep -q "Update key mismatch" "$TMP/log"
echo "release-security: unrelated signing key rejected"
