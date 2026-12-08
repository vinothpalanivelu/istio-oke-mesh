#!/usr/bin/env bash
# Mesh policy guardrails. Usage: scripts/policy-check.sh [dir]
set -euo pipefail
dir="${1:-mesh-config}"
fail=0

if grep -rEn --include='*.yaml' --include='*.yml' 'mode:[[:space:]]*(DISABLE|PERMISSIVE)' "$dir"; then
  echo "FAIL: PeerAuthentication must be STRICT (found DISABLE/PERMISSIVE)"; fail=1
fi
if grep -rEn --include='*.yaml' --include='*.yml' 'principals:[[:space:]]*\[[[:space:]]*"?\*' "$dir"; then
  echo "FAIL: wildcard principals are not allowed"; fail=1
fi
for f in $(grep -rlE --include='*.yaml' --include='*.yml' '^kind:[[:space:]]*Namespace' "$dir" || true); do
  if ! grep -qE 'istio-injection:[[:space:]]*enabled|istio.io/dataplane-mode:[[:space:]]*ambient' "$f"; then
    echo "FAIL: $f declares a Namespace without a mesh enrollment label"; fail=1
  fi
done

if [ "$fail" -eq 0 ]; then echo "policy-check: OK"; fi
exit "$fail"
