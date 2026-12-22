#!/usr/bin/env bash
# Runs the gdUnit4 test suites headless. Usage: run_tests.sh [res://tests/...] [...]
# With no args, runs res://tests/unit and res://tests/scenarios. Pass explicit
# unit/scenario paths to run a subset. A bare `res://tests` arg is mapped to the
# same default pair, so the parked suites in tests/retired/ are never scanned.
set -euo pipefail

if [ $# -eq 0 ] || [ "$1" = "res://tests" ]; then
  set -- "res://tests/unit" "res://tests/scenarios"
fi
args=()
for p in "$@"; do
  args+=(-a "$p")
done
GODOT_BIN="$(command -v godot)" addons/gdUnit4/runtest.sh --headless "${args[@]}" --ignoreHeadlessMode
