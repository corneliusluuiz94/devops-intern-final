#!/usr/bin/env bash
# healthcheck.sh - assert that a URL returns HTTP 200.
# Usage: healthcheck.sh [URL]   (default: http://localhost:8080)
set -euo pipefail

URL="${1:-http://localhost:8080}"

if ! command -v curl >/dev/null 2>&1; then
    echo "ERROR: curl is required but not installed" >&2
    exit 2
fi

# curl exits non-zero on connection failure; capture that without tripping set -e.
status="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$URL" || true)"

if [ "$status" = "200" ]; then
    echo "OK: $URL returned 200"
    exit 0
fi

if [ -z "$status" ] || [ "$status" = "000" ]; then
    echo "FAIL: could not connect to $URL (no HTTP response)" >&2
else
    echo "FAIL: $URL returned $status, expected 200" >&2
fi
exit 1
