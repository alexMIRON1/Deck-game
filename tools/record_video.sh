#!/usr/bin/env bash
# Plays a demo in the real game and saves it as an mp4, plus a GIF with the same name
# that a pull request can show.
# Usage: tools/record_video.sh DEMO.gd OUT.mp4   (set GODOT=/path/to/godot if not on PATH)
# Needs ffmpeg, and xvfb-run on a machine without a screen (Claude's cloud sessions).
# Fails if a check in the demo fails, Godot reports an error, or the demo never finishes.
set -euo pipefail

[ $# -eq 2 ] || { echo "Usage: tools/record_video.sh DEMO.gd OUT.mp4"; exit 2; }
[[ "$2" == *.mp4 ]] || { echo "FAIL: the output name must end in .mp4"; exit 2; }
demo="$(realpath "$1")"
out="$(realpath -m "$2")"
cd "$(dirname "$0")/.."

GODOT="${GODOT:-$(command -v godot || true)}"
[ -n "$GODOT" ] || { echo "FAIL: Godot not found (set GODOT=...)"; exit 1; }
command -v ffmpeg >/dev/null || { echo "FAIL: ffmpeg not found"; exit 1; }

screen=()
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null; then
	screen=(xvfb-run -a -s "-screen 0 1280x720x24")
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# timeout stops an endless loop that never reaches the next frame.
timeout 120 "$GODOT" --headless --path . --import >"$work/import.log" 2>&1 || { cat "$work/import.log"; exit 1; }

# --write-movie saves every frame, so the video is smooth even on a slow machine.
# --quit-after stops a stuck demo after 2 minutes of video (3600 frames at 30 per second).
status=0
timeout 300 "${screen[@]}" "$GODOT" --path . --audio-driver Dummy --resolution 1280x720 \
	--write-movie "$work/raw.avi" --fixed-fps 30 --quit-after 3600 \
	--script "$demo" >"$work/run.log" 2>&1 || status=$?

grep -E '^(CHECK|DEMO)' "$work/run.log" || true
if [ "$status" -ne 0 ] || ! grep -q '^DEMO FINISHED, failed checks: 0$' "$work/run.log" \
		|| grep -qE 'SCRIPT ERROR|Parse Error|^ERROR' "$work/run.log"; then
	echo "FAIL: the demo did not pass (exit code $status). Godot output:"
	cat "$work/run.log"
	exit 1
fi

mkdir -p "$(dirname "$out")"
# yuv420p and faststart let browsers play it.
ffmpeg -y -loglevel error -i "$work/raw.avi" -c:v libx264 -crf 23 -pix_fmt yuv420p \
	-c:a aac -movflags +faststart "$out"
# Few colours and no dithering suit the flat placeholder art and keep the GIF small.
gif="${out%.*}.gif"
ffmpeg -y -loglevel error -i "$out" -filter_complex \
	"fps=10,scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=64[p];[b][p]paletteuse=dither=none" "$gif"
echo "OK: $out ($(du -h "$out" | cut -f1)), $gif ($(du -h "$gif" | cut -f1))"
