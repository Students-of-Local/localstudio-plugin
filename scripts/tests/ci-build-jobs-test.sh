#!/usr/bin/env bash
# scripts/ci-build-jobs.sh fits rustc parallelism to the pool job's memory.
set -euo pipefail
script=$(git rev-parse --show-toplevel)/scripts/ci-build-jobs.sh
gib=$((1024 * 1024 * 1024))
fail=0

check() {
  local want=$1 jobs=$2 mem=$3 got
  if [ -n "$jobs" ]; then
    got=$(TENTMAKER_JOBS=$jobs CI_POOL_MEMORY_MAX="$mem" "$script")
  else
    got=$(env -u TENTMAKER_JOBS CI_POOL_MEMORY_MAX="$mem" "$script")
  fi
  if [ "$got" = "$want" ]; then
    echo "ok   jobs=${jobs:-unset} mem=$mem -> $got"
  else
    echo "FAIL jobs=${jobs:-unset} mem=$mem: want $want, got $got"
    fail=1
  fi
}

check 1 6 $((3 * gib))   # chapel1: 6 CPUs, 3 GiB
check 2 6 $((5 * gib))   # abbey1: 5 GiB
check 3 6 $((6 * gib))   # parish1: 6 GiB
check 4 6 $((8 * gib))   # 8 GiB
check 2 2 $((6 * gib))   # CPUs bind before memory
check 1 6 $((1 * gib))   # under one rustc's worth still builds
check 6 6 0              # no limit found: TENTMAKER_JOBS as is
want=$(nproc); [ "$want" -le 2 ] || want=2
check "$want" "" $((4 * gib))   # TENTMAKER_JOBS unset: nproc, then memory

# Without the override it reads a real number from this machine.
got=$(env -u CI_POOL_MEMORY_MAX "$script")
case "$got" in
  '' | *[!0-9]* | 0) echo "FAIL unset override: got '$got'"; fail=1 ;;
  *) echo "ok   real cgroup -> $got" ;;
esac
exit "$fail"
