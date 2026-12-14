#!/usr/bin/env bash
# Checks the project the way Godot would, plus the hard rules from CLAUDE.md.
# Usage: tools/check_rules.sh   (set GODOT=/path/to/godot if it is not on PATH)
set -uo pipefail
cd "$(dirname "$0")/.."

fail=0
problem() { echo "FAIL: $*"; fail=1; }

# --- Rules that need no Godot -------------------------------------------------------------
# .godot/ and secrets must never be in git.
if git ls-files | grep -qE '^\.godot/|export_presets\.cfg$|\.(keystore|jks|p12)$'; then
	problem "generated or secret files are tracked by git:"
	git ls-files | grep -E '^\.godot/|export_presets\.cfg$|\.(keystore|jks|p12)$'
fi

# Every script needs its .uid file committed next to it (Godot makes it on first open).
while IFS= read -r gd; do
	[ -f "${gd}.uid" ] || echo "NOTE: ${gd}.uid missing; open the project in Godot once and commit it"
done < <(git ls-files '*.gd')

# Randomness only through the Rng autoload, so matches can be replayed from a seed.
if grep -rnE '\b(randi|randf|randi_range|randf_range|randomize|RandomNumberGenerator\.new)\(' \
		--include='*.gd' scripts | grep -v '^scripts/autoload/rng\.gd:'; then
	problem "random calls outside scripts/autoload/rng.gd (use the Rng autoload)"
fi

# Signals up, calls down: no climbing the tree.
if grep -rnE 'get_node\("\.\./|\$"?\.\./' --include='*.gd' scripts; then
	problem "parent paths like get_node(\"../..\") (use signals, %UniqueName or exported refs)"
fi

# --- Godot checks --------------------------------------------------------------------------
GODOT="${GODOT:-$(command -v godot || true)}"
if [ -z "$GODOT" ]; then
	echo "SKIP: Godot not found (set GODOT=...). Script errors were NOT checked."
else
	log="$(mktemp)"
	"$GODOT" --headless --path . --import >"$log" 2>&1
	while IFS= read -r gd; do
		"$GODOT" --headless --path . --check-only --script "res://$gd" >>"$log" 2>&1
	done < <(git ls-files '*.gd')
	"$GODOT" --headless --path . --quit-after 30 >>"$log" 2>&1
	if grep -nE 'SCRIPT ERROR|Parse Error|^ERROR|Failed to load' "$log"; then
		problem "Godot reported errors (full log: $log)"
	fi
fi

if [ "$fail" -eq 0 ]; then echo "OK: all checks passed"; fi
exit "$fail"
