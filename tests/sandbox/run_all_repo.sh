#!/bin/bash
# Runs every tests/sandbox/test_*.gd suite from the REPO root and exits non-zero
# if any suite fails, errors or times out.
# Give suite names to run only those:  tests/sandbox/run_all_repo.sh test_player[.gd]
# (bare names, with or without the .gd suffix and with or without a path prefix).
# A suite fails on: timeout, non-zero exit, a "Lambda capture" line, a "SCRIPT ERROR" line (Godot keeps
# running after a runtime script error, so this is the only way an error shows up), or no "checks, 0 failed" line.
# When a suite fails, its offending lines (SCRIPT ERROR) and the last 15 lines of output are printed.
# Companion to the verbatim sandbox copy tests/sandbox/run_all.sh, which assumes a sandbox checkout
# layout (cd tests/ + glob tests/test_*.gd) and therefore runs nothing from a repo checkout.
# This wrapper maps suite names to tests/sandbox/ paths with the repo root as --path;
# run_all.sh itself is left byte-identical (see BASELINE.md).
cd "$(dirname "$0")/../.." || exit 1
rc=0
suites=()
if [ $# -eq 0 ]; then
	suites=(tests/sandbox/test_*.gd)
else
	for s in "$@"; do
		s="${s%.gd}"
		s="${s##*/}"
		[ "$s" = "test_base" ] && continue
		suites+=("tests/sandbox/$s.gd")
	done
fi
for t in "${suites[@]}"; do
	[ "$t" = "tests/sandbox/test_base.gd" ] && continue
	echo "== $t"
	out=$(timeout 120 godot --headless --path . -s "$t" 2>&1)
	code=$?
	echo "$out" | grep -E "^(PASS|FAIL)|checks,|SCRIPT ERROR"
	why=""
	if [ $code -eq 124 ]; then why="timed out"
	elif [ $code -ne 0 ]; then why="exit code $code"
	elif echo "$out" | grep -q "Lambda capture"; then why="logged a freed lambda capture"
	elif echo "$out" | grep -q "SCRIPT ERROR"; then why="logged a SCRIPT ERROR"
	elif ! echo "$out" | grep -q "checks, 0 failed"; then why="did not report a result"
	fi
	if [ -n "$why" ]; then
		echo "FAIL: $t $why"
		echo "$out" | grep -E -A1 "SCRIPT ERROR|Lambda capture"
		echo "--- last lines of $t ---"
		echo "$out" | tail -n 15
		echo "--- end ---"
		rc=1
	fi
done
exit $rc
