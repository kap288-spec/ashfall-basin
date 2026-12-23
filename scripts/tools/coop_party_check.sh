#!/bin/bash
# Co-op stage 3 check: a host and two crew games, headless, on port 24690,
# on day 3: the world set up for three, riding the two quads (two seats
# each), parking, and sleeping together into day 4
# (scripts/tools/coop_party_check.gd). Takes two to four minutes. It also
# checks every game saw the quads parked in the same spots.
cd "$(dirname "$0")/../.." || exit 1
OUT=$(mktemp -d)
CODE=XHQK-0NAZ
run() { godot --headless --path . -s scripts/tools/coop_party_check.gd -- --port=24690 "$@"; }
run --role=host --host --players=3 --day=3 --name=Cal > "$OUT/host.log" 2>&1 &
sleep 3
for i in 1 2; do
	run --role="crew$i" --index="$i" --join="$CODE" --name="Crew$i" > "$OUT/crew$i.log" 2>&1 &
done
wait
grep -hE "^(PASS|FAIL|TIMEOUT|BAD)|SCRIPT ERROR" "$OUT"/*.log
# Every game must have the quads in about the same spots once parked.
python3 - "$OUT" <<'EOF'
import re, sys, glob
spots = {}
for path in glob.glob(sys.argv[1] + "/*.log"):
    for line in open(path):
        m = re.match(r"QPOS\[(\w+)\] phase=3 (.*)", line)
        if m:
            spots[m.group(1)] = [tuple(map(float, s.split(","))) for s in m.group(2).split()]
ok = len(spots) == 3
for role, quads in spots.items():
    for i, (x, z) in enumerate(quads):
        hx, hz = spots.get("host", quads)[i]
        if ((x - hx) ** 2 + (z - hz) ** 2) ** 0.5 > 0.75:
            ok = False
            print(f"QUADS APART: quad {i} on {role} at {x:.2f},{z:.2f}, on the host's at {hx:.2f},{hz:.2f}")
print("QUADS AGREE" if ok else "QUADS DISAGREE", spots)
sys.exit(0 if ok else 1)
EOF
AGREE=$?
echo "Logs: $OUT"
[ $AGREE -eq 0 ] && ! grep -qE "^(FAIL|TIMEOUT)|SCRIPT ERROR" "$OUT"/*.log
