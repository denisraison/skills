#!/usr/bin/env bash
# Generates one project per language per run, with the rules file appended to the agent's system prompt.
# The agent can only write files, so it can't run (or fix) its own tests; check.sh does that.
# Usage: gen.sh <rules.md> <bench-dir> <out-dir> [runs=2]
# Set LANGS="ts py" to limit languages. Output: <out-dir>/<lang>-<run>/
set -uo pipefail

rules=$(realpath "$1"); bench=$(realpath "$2"); out=$(realpath -m "$3"); runs=${4:-2}
spec=$(cat "$bench/spec.txt")

while IFS='|' read -r key name notes _; do
  [ -n "${LANGS:-}" ] && [[ " $LANGS " != *" $key "* ]] && continue
  prompt=${spec//LANGNOTES/$notes}
  prompt=${prompt//LANG/$name}
  for run in $(seq 1 "$runs"); do
    dir="$out/$key-$run"
    mkdir -p "$dir"
    (cd "$dir" && printf '%s' "$prompt" | timeout 900 claude -p --setting-sources project \
      --append-system-prompt-file "$rules" --tools "Write,Edit,Read,Glob" --permission-mode acceptEdits \
      > _final.md 2>&1) &
  done
done < "$bench/langs.txt"
wait
ls "$out"
