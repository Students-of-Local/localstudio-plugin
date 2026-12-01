#!/usr/bin/env bash
set -euo pipefail
check='cd linux && cargo fmt --check && cargo clippy --all-targets -- -D warnings && cargo build'
if [ "${RUNNER_ENVIRONMENT:-}" = github-hosted ]; then
  exec nix develop ./linux --command bash -euc "$check"
fi
exec bash -euc "$check"
