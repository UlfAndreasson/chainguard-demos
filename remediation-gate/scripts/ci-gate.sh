#!/usr/bin/env bash
# CI policy gate: block any image with Critical/High CVEs.
# grype returns non-zero when a vuln at or above --fail-on is found,
# so `set -e` turns a failing policy into a failing build step.
set -euo pipefail
IMG="${1:?usage: ci-gate.sh <image>}"
echo "[gate] Scanning ${IMG} against release policy (no Critical/High)..."
grype "${IMG}" --fail-on high -q
echo "[gate] PASS — ${IMG} meets release policy."
