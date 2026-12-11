---
name: eval-agent-rules
description: Check whether a change to agent instructions (a global AGENTS.md or CLAUDE.md, a coding-style rule, a skill) actually changes the code agents write. Runs the agent headless on a fixed task with the old and the new rules, several runs each, then checks the output from outside the model (compile, its own tests, a hidden input with an exact expected output, error exits) and ends with a human read. Use when the user says "eval this rule", "does this rule change anything", "run an eval before and after", "test our AGENTS.md change", "check the code it writes now", or edits coding-style or testing rules and wants proof.
---

# Eval agent rules

A rule only earns its place if the code changes. This skill runs the same task with the old rules and the new ones, checks every output from outside the model, and shows the human the code to judge.

## The loop

1. **Say the intent and the check first.** What should change in the code, and how you'll see it (a class becomes plain data plus functions, tests drive the real CLI, a silent fallback becomes an error). Write it down before generating anything.
2. **Pick a bench.** Use `references/orders-bench/` for coding-style and testing rules. It's a small CLI spec, the same in TypeScript, Python, Rust and Go, with real traps: half-up rounding where floats round down, tax on the total vs per row, invalid rows with line numbers, Excel's byte order mark, error exits. For other rules, write a new bench in the same shape (see "Bench format").
3. **Generate.** One baseline with the old rules, two or more runs with the new:
   ```sh
   git show HEAD:path/to/AGENTS.md > /tmp/eval/old.md
   scripts/gen.sh /tmp/eval/old.md references/orders-bench /tmp/eval/old 1
   scripts/gen.sh path/to/AGENTS.md references/orders-bench /tmp/eval/new 2
   ```
   Runs go in parallel, one agent per language per run. `LANGS="ts py"` limits languages.
4. **Check from outside.** Put the toolchains on PATH, then run the checker on every dir:
   ```sh
   nix shell nixpkgs#cargo nixpkgs#rustc nixpkgs#gcc nixpkgs#go nixpkgs#python3Packages.pytest \
     -c scripts/check.sh references/orders-bench /tmp/eval/new/* /tmp/eval/old/*
   ```
   Each line reports its own tests, the hidden input against `expected.json`, warnings seen, and the two error exits. A failure: read `_tests.log` in that dir and quote the raw error, don't guess.
5. **Read the code.** Correctness checks itself, taste doesn't. Compare old vs new on what the rule targets: list function and type names, read one test file per language, quote a short before and after. Show the user one real file to judge; their blind call settles readability, not yours.
6. **Fix the rule, rerun.** If something got worse (often it does: a "pure functions" rule made one run swallow bad input), fix the wording and go again. Stop when every language passes and the user likes what they read.

Repeat what matters: one run is one sample. Say how many runs a claim rests on.

## Gotchas

- **The global instructions load anyway.** `claude -p` reads the user's global CLAUDE.md even with `--setting-sources project` and `CLAUDE_CODE_DISABLE_CLAUDE_MDS=1`. `--bare` skips it but also skips OAuth ("Not logged in"). So the baseline is "live global file + old rules" vs "live global file + new rules". That's still a fair A/B as long as the live file is the old version. If the new rules are already switched in, both arms carry them: diff the outputs only against an older run, or say so.
- **The agent can't run its own tests here**, on purpose, so check.sh is the real judge. That means slips a normal session would catch show up as test failures:
  - Go runs paste a literal byte order mark (U+FEFF) into source strings, which Go rejects ("illegal byte order mark"). Seen in 5 of 5 Go runs. Report it, then escape it in a copy to judge the rest.
  - Tests hardcode standard library error text from memory and fail on a newer version (Go 1.27's `bare " in non-quoted-field`).
- **Rust needs a linker.** Without `gcc` in the nix shell, cargo fails with "linker `cc` not found".
- **Runs are expensive.** Eight parallel agents on a frontier model is a real spend. Smoke-test a bench change with `LANGS=ts` and one run first.

## Bench format

A bench is a directory with:

- `spec.txt`: the task prompt. `LANG` becomes the language name, `LANGNOTES` the per-language notes.
- `langs.txt`: one line per language, `key|Name|notes|test command|run command`.
- `hidden.sh`: run inside a generated project with the run command as arguments; prints one line of `name=value` results. Keep the hidden input out of `spec.txt` so the agent can't fit to it.
- Whatever `hidden.sh` reads (for the orders bench, `hidden.csv` and `expected.json`).

Never edit a bench's expected output to make a run pass. If the spec was ambiguous, fix the spec and rerun everything.
