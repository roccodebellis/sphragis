#!/bin/bash
# Renders the animations in assets/ from the examples, with the same code that draws on the screen.
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d) # macOS empties its temporary folder by itself

render() { # example, animation, seconds to hold the last frame
	local name="$1-$2"
	.build/release/sphragis frames "$2" "$work/$name" --config "examples/$1/config.json"
	ffmpeg -v error -y -framerate 60 -i "$work/$name/%04d.png" \
		-vf "tpad=stop_mode=clone:stop_duration=$3,scale=1512:-2:flags=lanczos,format=yuv420p" \
		-c:v libx264 -crf 16 -movflags +faststart "assets/$name.mp4"
	ffmpeg -v error -y -i "assets/$name.mp4" \
		-vf "fps=30,scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=64[p];[b][p]paletteuse=dither=none" \
		-loop 0 "assets/$name.gif"
}

render rd login 1.5
render rd unlock 1.5
render initials login 1.5
ls -la assets
