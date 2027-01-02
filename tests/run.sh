#!/bin/bash
# Alle Testteile gleichzeitig, jeder mit eigenem Spielstand.
# GODOT=/pfad/zu/godot tests/run.sh
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d)
pids=()
for part in welt jagd nest basis zwei waffen kampf pruefstand marder schmiede kombos; do
	XDG_DATA_HOME="$tmp/$part" timeout 170 "${GODOT:-godot}" --headless --fixed-fps 60 -s tests/bot.gd -- --part=$part > "$tmp/$part.log" 2>&1 &
	pids+=($!)
done
"${GODOT:-godot}" --headless -s tests/balance.gd > "$tmp/balance.log" 2>&1 &
pids+=($!)
status=0
for pid in "${pids[@]}"; do wait "$pid" || status=1; done
# Ein Skriptfehler bricht einen Teil still ab, das zählt nicht als bestanden.
if grep -lq "SCRIPT ERROR" "$tmp"/*.log; then
	echo "FEHLER: Skriptfehler in $(grep -l "SCRIPT ERROR" "$tmp"/*.log | xargs -n1 basename | tr '\n' ' ')"
	status=1
fi
grep -hE "ok$|FEHLER|Warnung|bestanden|hängt|SCRIPT ERROR|   at: .*gd|aufbau" "$tmp"/*.log
rm -r "$tmp"
exit $status
