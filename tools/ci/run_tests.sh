#!/usr/bin/env bash
# Runs the gdUnit4 test suites headless. Usage: run_tests.sh [res://tests/...] [...]
# With no args, runs res://tests/unit and res://tests/scenarios. tests/sandbox/
# is NEVER scanned here: it holds SceneTree suites (run via
# tests/sandbox/run_all_repo.sh) whose untyped sandbox code plus cut
# range/Target content fail to parse under this repo's warnings-as-errors,
# making gdUnit4 discovery abort (see BASELINE.md section 7, buckets B+C).
# Pass explicit unit/scenario paths to run a subset; explicit tests/sandbox
# paths are rejected below with a pointer to the repo-root runner. A bare
# `res://tests` arg is mapped to the same default pair so a whole-tree scan
# can never re-mask the suites.
set -euo pipefail

if [ $# -eq 0 ] || [ "$1" = "res://tests" ]; then
  set -- "res://tests/unit" "res://tests/scenarios"
fi
for p in "$@"; do
  case "$p" in
    *tests/sandbox*)
      echo "run_tests.sh never scans tests/sandbox/ (SceneTree suites abort gdUnit4 discovery); run bash tests/sandbox/run_all_repo.sh instead." >&2
      exit 2
      ;;
  esac
done
args=()
for p in "$@"; do
  args+=(-a "$p")
done
GODOT_BIN="$(command -v godot)" addons/gdUnit4/runtest.sh --headless "${args[@]}" --ignoreHeadlessMode
