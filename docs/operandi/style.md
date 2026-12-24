# Atoshell Style Guide

## Where changes belong

- `atoshell.sh` dispatches commands and the interactive menu. One script per command.
- `funcs/helpers.sh` loads runtime helpers. Source algorithms, import and rendering
  only where needed. Keep adapters in their own projects; no sibling dependencies.
- Keep the shebang and purpose header. Explain non-obvious intent, not the steps.
  Help is plain text in `funcs/help/`; the menu uses the root command rows.
  Align visible columns consistently. Test rendered text, not source whitespace.
- Update relevant examples, tests and CHANGELOG with behavior changes. Keep
  `VERSION`, package metadata, aliases, launchers and CLI output in agreement.

## Bash and data

- `set -euo pipefail`; quote expansions. Use `_private_helpers`, `local snake_case`
  and `UPPER_CASE` constants. Set process flags explicitly, not from ambient env.
- Support Bash 4.3: guard possibly empty arrays with `"${array[@]+"${array[@]}"}"`.
  Use `_jq_text` when passing raw jq text to Bash to avoid CRLF mismatches.
- Detect JSON mode before setup. Use `_setup` for writes and `_setup_readonly` for
  reads (lock-free unless a lock or journal is visible). Mutations take
  `_state_write_lock`, which recovers and checks IDs; revalidate under it.
- Keep project writes inside `.atoshell/` except for documented init/update files.
  Use the transaction helpers for multi-file changes. Check I/O failures explicitly:
  conditional calls can suppress errexit. Retain originals until commit succeeds.
- Parse config as data. Validate decimal IDs and budgets before arithmetic.
  Use configured status, priority, type and size labels; disciplines are fixed.
  Preserve ticket and comment fields: Atoshell's JSON shape is the schema other
  tools adapt to.
- Feed large data through files or stdin, not argv. Prefer one jq pass to repeated
  processes per row. Measure before optimizing ranking or filters.
- Sanitize terminal output, not stored JSON. Use `_out`/`_outln` for literal text
  and `_outf` with a static format. Use `_cli_error`/`_json_error` and exit on failure.

## Verification

Start with the failing case, then exercise shared paths. Run the smallest relevant
test file first and never ignore a focused failure; CI runs the full suite. Use [the suite](../../tests/README.md)
for broad changes and releases. Check status, both streams and persisted state.
Use `tests/helpers/setup.bash` and isolated fixtures; stub only the missing tool.
Keep disposable captures out of runtime state. Avoid host paths and new dependencies;
`curl` belongs to install and update only.

```bash
bash atoshell.sh help
bash bin/ato show board -h
bats tests/unit/state.bats
bats tests/unit
```

Check Linux, modern Homebrew Bash on macOS and Git Bash on Windows as applicable.
On Windows use `bats.cmd` from the repo root. If MSYS fails before startup, first
check a minimal Git Bash invocation and the shipped launcher. Report harness
failures separately rather than adding project-specific workarounds.
