#!/usr/bin/env bash
# Alto 0.0.21 hard-codes host "0.0.0.0". Bind to $ALTO_HOST instead (default 127.0.0.1).
# Usage: alto-bind-host.sh <path to node_modules/@pimlico/alto>
# This modifies GPL-3.0-or-later code; the change itself is GPL-3.0-or-later.
set -euo pipefail
f="$1/esm/rpc/server.js"
grep -q 'process.env.ALTO_HOST' "$f" && { echo "already patched"; exit 0; }
sed -i 's|host: "0.0.0.0"|host: process.env.ALTO_HOST ?? "127.0.0.1"|' "$f"
grep -n 'ALTO_HOST' "$f"
