#!/usr/bin/env bash
# Re-records docs/demo.gif and docs/screenshot.png with Godot's Movie Maker mode.
# Needs: a Godot 4 binary (set GODOT=...) with a real renderer (not --headless) and ffmpeg.
set -euo pipefail
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
mkdir -p docs
# 11.5 seconds at 30 fps; `--autopilot` makes scripts/autopilot.gd fill the bowl and pet the animals.
"$GODOT" --path . --resolution 1280x720 --write-movie docs/_demo.avi --fixed-fps 30 --quit-after 345 -- --autopilot
ffmpeg -y -ss 0.8 -t 10.2 -i docs/_demo.avi \
  -vf "fps=12,scale=640:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
  docs/demo.gif
ffmpeg -y -ss 2.2 -i docs/_demo.avi -frames:v 1 docs/screenshot.png
rm docs/_demo.avi
