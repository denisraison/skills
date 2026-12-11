#!/usr/bin/env bash
# Runs each generated project's own tests, then the bench's hidden check.
# Usage: check.sh <bench-dir> <run-dir>...   (run dirs are named <lang>-<run>, as gen.sh makes them)
# Toolchains must be on PATH, see SKILL.md.
set -uo pipefail
export CARGO_NET_OFFLINE=true GOTOOLCHAIN=local

bench=$(realpath "$1"); shift

for dir in "$@"; do
  dir=$(realpath "$dir")
  key=$(basename "$dir" | cut -d- -f1)
  line=$(grep "^$key|" "$bench/langs.txt")
  if [ -z "$line" ]; then
    echo "$(basename "$dir"): no '$key' entry in langs.txt"
    continue
  fi
  IFS='|' read -r _ _ _ test_cmd run_cmd <<< "$line"

  cd "$dir" || continue
  tests=FAIL
  bash -c "timeout 600 $test_cmd" > _tests.log 2>&1 && tests=pass
  # shellcheck disable=SC2086 # run_cmd is a command line on purpose
  hidden=$("$bench/hidden.sh" $run_cmd)
  printf '%-8s tests=%s %s\n' "$(basename "$dir")" "$tests" "$hidden"
done
