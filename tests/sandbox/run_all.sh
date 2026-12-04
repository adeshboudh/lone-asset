#!/bin/bash
# Runs every tests/test_*.gd headless and exits non-zero if any test fails, errors or times out.
# Give file names to run only those:  tests/run_all.sh tests/test_player.gd
# A test fails on: timeout, non-zero exit, a "Lambda capture" line, a "SCRIPT ERROR" line (Godot keeps
# running after a runtime script error, so this is the only way an error shows up), or no "checks, 0 failed" line.
# When a suite fails, its offending lines (SCRIPT ERROR) and the last 15 lines of output are printed.
cd "$(dirname "$0")/.." || exit 1
rc=0
suites=("$@")
[ ${#suites[@]} -eq 0 ] && suites=(tests/test_*.gd)
for t in "${suites[@]}"; do
	[ "$t" = "tests/test_base.gd" ] && continue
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
