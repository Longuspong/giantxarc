#!/bin/bash
# Prüfstand fürs Balancing: Schaden am Übungsgegner und Jagden mit allen Grundwaffen.
# GODOT=/pfad/zu/godot tests/arena.sh [Läufe] [Stufe]
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d)
run() {
	XDG_DATA_HOME="$tmp/$1$2" timeout 170 "${GODOT:-godot}" --headless --fixed-fps 60 -s tests/arena.gd -- "$@" 2>&1 | grep -E "^  |ERROR|at: .*gd"
}
run stand &
for giant in rammbock marder; do
	for weapon in blades sword hammer axe; do
		run $weapon $giant "${1:-3}" "${2:-1}" &
		[ "$(jobs -r | wc -l)" -ge "$(nproc)" ] && wait -n
	done
done
wait
rm -r "$tmp"
