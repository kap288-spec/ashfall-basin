#!/bin/bash
# Co-op check: a host and 1 to 3 crew games, headless, on port 24690,
# acting out the start of day 1 (scripts/tools/coop_check.gd). Takes about
# two and a half minutes. Usage: scripts/tools/coop_check.sh [players]
cd "$(dirname "$0")/../.." || exit 1
PLAYERS=${1:-2}
OUT=$(mktemp -d)
run() { godot --headless --path . -s scripts/tools/coop_check.gd -- --port=24690 "$@"; }
run --role=host --host --players="$PLAYERS" --name=Cal > "$OUT/host.log" 2>&1 &
sleep 3
for i in $(seq 1 $((PLAYERS - 1))); do
	run --role="crew$i" --index="$i" --join --name="Crew$i" > "$OUT/crew$i.log" 2>&1 &
done
wait
grep -hE "^(PASS|FAIL|TIMEOUT)|SCRIPT ERROR" "$OUT"/*.log
echo "Logs: $OUT"
! grep -qE "^(FAIL|TIMEOUT)|SCRIPT ERROR" "$OUT"/*.log
