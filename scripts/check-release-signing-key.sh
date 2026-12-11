#!/usr/bin/env bash
set -euo pipefail
key="$(realpath "$1")"
cd "$(dirname "$0")/.."
actual="$(openssl pkey -in "$key" -pubout -outform DER | tail -c 32 | openssl base64 -A)"
expected="$(sed -n 's/^(define current-update-public-key "\([^"]*\)".*/\1/p' racket/update-trust.rkt)"
[[ -n "$expected" && "$actual" == "$expected" ]] || { echo "Update key mismatch" >&2; exit 1; }
echo "Update key matches retained product trust root"
