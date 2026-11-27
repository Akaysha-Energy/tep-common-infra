#!/usr/bin/env bash
# Shared network teardown is intentionally prohibited by lifecycle protection.
set -euo pipefail
[[ "${1:-}" == dev || "${1:-}" == prod ]] || { echo 'Only DEV configured' >&2; exit 1; }
echo 'Shared hub and VPN gateway are protected. No destroy operation is permitted by this script.'
echo 'Use a separate approved decommission process with backup and dependency review.'
