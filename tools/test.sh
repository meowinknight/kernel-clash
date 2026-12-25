#!/bin/sh
# Runs the rule checks and the CPU matchups in parallel. Exits non-zero if anything fails.
cd "$(dirname "$0")/.." || exit 1
# A script that does not parse would hang until the timeout, so check that first.
timeout 20 ./godot --headless --check-only --script res://tools/test.gd 2>&1 | grep -A1 'ERROR' && exit 1
pids=""
for part in "rules" "flow" "online" "sync 0 2" "sync 1 2" "cpu 0 5" "cpu 1 5" "cpu 2 5" "cpu 3 5" "cpu 4 5"; do
	timeout 58 ./godot --headless res://tools/test.tscn -- $part 2>&1 | awk '/^FAILED: 0$/{ok=1} /ERROR/{bad=1} NF && !/^Godot/{print} END{exit !ok || bad}' &
	pids="$pids $!"
done
bad=0
for p in $pids; do wait "$p" || bad=1; done
[ $bad = 0 ] && echo "ALL PASSED" || echo "SOMETHING FAILED"
exit $bad
