#!/usr/bin/env bash
# Checks the project the way Godot would, plus the hard rules from CLAUDE.md.
# Usage: tools/check_rules.sh   (set GODOT=/path/to/godot if it is not on PATH)
# On Windows (Git Bash) point GODOT at the *console* build, e.g.
#   GODOT="/c/Godot/Godot_v4.7.2-stable_win64_console.exe" tools/check_rules.sh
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

# Every tracked GDScript file (never .godot/ or addons someone else wrote).
mapfile -t scripts < <(git ls-files '*.gd' | grep -v '^addons/')

# Show matches, but skip lines that are only comments.
find_code() {
	[ "${#scripts[@]}" -eq 0 ] && return 1
	grep -HnP "$1" "${scripts[@]}" | grep -vP '^[^:]+:[0-9]+:\s*#'
}

# Randomness only through the Rng autoload (scripts/autoload/rng.gd), so a match can be
# replayed from its seed. Rng.roll_die(...) is fine; randi(), rng.randf(), arr.shuffle() are not.
RANDOM_NAMES='randi|randf|randi_range|randf_range|randfn|randomize'
if find_code "(?<![\w.])(${RANDOM_NAMES})\s*\(|(?<!\bRng)\.(${RANDOM_NAMES}|shuffle|pick_random)\s*\(|RandomNumberGenerator\.new" \
		| grep -v '^scripts/autoload/rng\.gd:'; then
	problem "random calls outside scripts/autoload/rng.gd (use the Rng autoload)"
fi

# Signals up, calls down: no climbing the tree.
if find_code 'get_node\(\s*"\.\.|\$"?\.\.(/|"|\b)|get_parent\s*\('; then
	problem "reaching up the tree (get_node(\"..\"), \$../, get_parent()); use signals, %UniqueName or exported refs"
fi

# Fixed Seed is for testing. Left in the scene, it makes every fight the same.
if grep -qE '^fixed_seed = ' scenes/battle/battle.tscn; then
	echo "NOTE: Fixed Seed is set in battle.tscn, so every fight repeats; set it back to 0 before committing"
fi

# --- Godot checks --------------------------------------------------------------------------
GODOT="${GODOT:-$(command -v godot || true)}"
if [ -z "$GODOT" ]; then
	echo "SKIP: Godot not found (set GODOT=...). Script errors were NOT checked."
else
	log="$(mktemp)"
	"$GODOT" --headless --path . --import >"$log" 2>&1
	# --check-only does not know every autoload name, so a script that uses one (like
	# MatchState) is reported as "Identifier not found". The real run below loads the
	# scenes with all autoloads, so skip those reports and let that run check the script.
	autoloads="$(sed -n '/^\[autoload\]/,/^\[/p' project.godot | grep -oP '^\w+(?==)' | paste -sd'|')"
	while IFS= read -r gd; do
		out="$("$GODOT" --headless --path . --check-only --script "res://$gd" 2>&1)"
		if [ -n "$autoloads" ] && grep -qE "Identifier not found: ($autoloads)\b" <<<"$out"; then
			echo "NOTE: $gd uses an autoload; only a full run checks it (it must be loaded by the main scene or a test scene)"
			out="$(grep -vE "Identifier not found: ($autoloads)\b|Failed to load script \"res://$gd\"|^\s+at: GDScript::reload" <<<"$out")"
		fi
		printf '%s\n' "$out" >>"$log"
	done < <(printf '%s\n' "${scripts[@]}")
	"$GODOT" --headless --path . --quit-after 30 >>"$log" 2>&1
	# Tests run as a scene, so the autoloads exist. The timeout stops a hung test.
	test_log="$(mktemp)"
	limit=()
	command -v timeout >/dev/null && limit=(timeout 15)
	"${limit[@]}" "$GODOT" --headless --path . res://tests/dice_test.tscn >"$test_log" 2>&1
	status=$?
	grep -E '^(PASS|FAIL)' "$test_log"
	cat "$test_log" >>"$log"
	rm -f "$test_log"
	if [ "$status" -ne 0 ]; then
		problem "tests/dice_test.tscn failed (exit code $status; 124 means it did not finish)"
	fi
	if grep -nE 'SCRIPT ERROR|Parse Error|^ERROR|Failed to load' "$log"; then
		problem "Godot reported errors (full log: $log)"
	else
		rm -f "$log"
	fi
fi

if [ "$fail" -eq 0 ]; then echo "OK: all checks passed"; fi
exit "$fail"
