#!/usr/bin/env bash
set -euo pipefail
[ "${RUNNER_ENVIRONMENT:-}" = self-hosted ] || exit 0
job="${1:?usage: ci-pool.sh <job>}"
rustup_version=1.29.3
rustup_sha256=b1c8cb14e30889e7e2999e6b69e62d9e9b9ffc0f4df8180564d306d9680e6c55
target_max_mb=12288

cache="${XDG_CACHE_HOME:-$RUNNER_TEMP/cache}"
export CARGO_HOME="${CARGO_HOME:-$cache/cargo}"
export RUSTUP_HOME="$cache/rustup"
export PATH="$CARGO_HOME/bin:$PATH"
mkdir -p "$cache" "$CARGO_HOME" "$RUSTUP_HOME"

exec 9>"$cache/rustup.lock"
flock 9
if [ "$(rustup --version 2>/dev/null | awk '{print $2}')" != "$rustup_version" ] || [ "$(command -v rustup)" != "$CARGO_HOME/bin/rustup" ]; then
  tmp="$(mktemp -d "$RUNNER_TEMP/rustup.XXXXXX")"
  curl -fsSL --retry 3 -o "$tmp/rustup-init" "https://static.rust-lang.org/rustup/archive/$rustup_version/x86_64-unknown-linux-gnu/rustup-init"
  echo "$rustup_sha256  $tmp/rustup-init" | sha256sum -c --quiet -
  chmod +x "$tmp/rustup-init"
  RUSTUP_INIT_SKIP_PATH_CHECK=yes "$tmp/rustup-init" -y --no-modify-path --profile minimal --default-toolchain none
  rm -rf "$tmp"
fi
rustup toolchain install
flock -u 9

target="$cache/target/$job"
mkdir -p "$target"
size_mb="$(du -sm "$target" | cut -f1)"
if [ "$size_mb" -gt "$target_max_mb" ]; then
  echo "target folder for $job is ${size_mb} MB, past ${target_max_mb} MB: starting it over"
  rm -rf "$target"
  mkdir -p "$target"
fi
build_jobs="$("$(dirname "$0")/ci-build-jobs.sh")"
echo "target folder for $job: ${size_mb} MB on $(hostname), $build_jobs build jobs (TENTMAKER_JOBS ${TENTMAKER_JOBS:-unset})"

{
  echo "CARGO_HOME=$CARGO_HOME"
  echo "RUSTUP_HOME=$RUSTUP_HOME"
  echo "CARGO_TARGET_DIR=$target"
  echo "CARGO_PROFILE_DEV_DEBUG=0"
  echo "CARGO_BUILD_JOBS=$build_jobs"
} >> "$GITHUB_ENV"
echo "$CARGO_HOME/bin" >> "$GITHUB_PATH"
