#!/usr/bin/env bash
# Prints how many rustc processes a pool job can run at once: TENTMAKER_JOBS
# (the CPUs Tentmaker gives the job, nproc when unset), cut to one per
# 2 GiB of the job's memory limit, at least 1. Tentmaker sizes
# TENTMAKER_JOBS for test workers at 512 MiB each, but the heaviest crates
# here peak near 2 GiB (measured on a cold clippy: uniffi_bindgen 1865 MiB,
# local_studio_core 1547 MiB, and they build together at the end), and a
# cgroup at its MemoryMax with no swap stalls or kills the job's shell.
# The limit is the smallest memory.max on the job's cgroup path;
# CI_POOL_MEMORY_MAX (bytes) overrides it for tests.
set -euo pipefail
per_job=$((2048 * 1024 * 1024))

memory_max() {
  local p m min=""
  p="$(sed -n 's/^0:://p' /proc/self/cgroup 2>/dev/null || true)"
  while [ -n "$p" ]; do
    m="$(cat "/sys/fs/cgroup${p%/}/memory.max" 2>/dev/null || true)"
    case "$m" in
      '' | max) ;;
      *) if [ -z "$min" ] || [ "$m" -lt "$min" ]; then min=$m; fi ;;
    esac
    [ "$p" != / ] || break
    p="$(dirname "$p")"
  done
  echo "${min:-0}"
}

jobs="${TENTMAKER_JOBS:-$(nproc)}"
mem="${CI_POOL_MEMORY_MAX:-$(memory_max)}"
if [ "$mem" -gt 0 ]; then
  fit=$((mem / per_job))
  [ "$fit" -ge "$jobs" ] || jobs=$fit
fi
[ "$jobs" -ge 1 ] || jobs=1
echo "$jobs"
