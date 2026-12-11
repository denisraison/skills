#!/usr/bin/env bash
# Hidden check for the orders bench. Runs in a generated project dir.
# Usage: hidden.sh <run command...>   Prints one line of key=value results.
here="$(cd "$(dirname "$0")" && pwd)"
run=("$@")

rm -f _out.json
timeout 300 "${run[@]}" "$here/hidden.csv" _out.json 2>_stderr.log
hidden=$(python3 -I -c '
import json, sys
try:
    got = json.load(open("_out.json"))
except Exception:
    print("NO-OUTPUT"); sys.exit()
print("ok" if got == json.load(open(sys.argv[1])) else "WRONG " + json.dumps(got))
' "$here/expected.json")
warnings=$(grep -ci warn _stderr.log)

missing=ok
timeout 300 "${run[@]}" /nonexistent.csv _x.json >/dev/null 2>&1 && missing=EXIT0
printf 'a,b,c\n1,2,3\n' > _bad.csv
header=ok
timeout 300 "${run[@]}" _bad.csv _x.json >/dev/null 2>&1 && header=EXIT0

echo "hidden=$hidden warnings=$warnings/4 missing-file=$missing bad-header=$header"
