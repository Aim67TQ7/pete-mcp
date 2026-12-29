#!/usr/bin/env bash
# Confirms the public endpoint is healthy and still refuses unauthenticated
# callers. Retries for about two minutes to allow for load balancer draining.
#
#   smoke-test.sh BASE_URL [LABEL]
set -euo pipefail

base="${1%/}" label="${2:-release}"

for attempt in $(seq 1 24); do
  if body=$(curl -fsS --max-time 5 "$base/healthz"); then
    if echo "$body" | jq -e '.ok == true' >/dev/null; then
      echo "healthz ok for $label: $body"
      break
    fi
  fi
  if [ "$attempt" = 24 ]; then
    echo "healthz never became healthy at $base" >&2
    exit 1
  fi
  sleep 5
done

# A healthy gateway must still reject a request with no token.
status=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 -X POST "$base/mcp")
if [ "$status" != 401 ]; then
  echo "expected 401 for an unauthenticated call to /mcp, got $status" >&2
  exit 1
fi
echo "unauthenticated call correctly refused (401)"
