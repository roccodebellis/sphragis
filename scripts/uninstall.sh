#!/bin/bash
# Stops sphragis and moves what install.sh added to the Trash. Your configuration and pictures stay.
set -euo pipefail

label=io.github.roccodebellis.sphragis
service="gui/$(id -u)/$label"
folder="$HOME/Library/Application Support/Sphragis"

if launchctl print "$service" >/dev/null 2>&1; then
	launchctl bootout "$service" || true
	for _ in 1 2 3 4 5; do
		launchctl print "$service" >/dev/null 2>&1 || break
		sleep 1
	done
	if launchctl print "$service" >/dev/null 2>&1; then
		echo "macOS did not stop it, so nothing was moved. Try again, or log out first." >&2
		exit 1
	fi
fi

mkdir -p "$HOME/.Trash"
trash=$(mktemp -d "$HOME/.Trash/sphragis.XXXXXX")
# Only what install.sh wrote: the folder goes too when it holds nothing else.
if [ "$(ls -A "$folder" 2>/dev/null)" = sphragis ]; then
	mv "$folder" "$trash/"
elif [ -f "$folder/sphragis" ]; then
	mv "$folder/sphragis" "$trash/"
fi
for item in "$HOME/Library/LaunchAgents/$label.plist" "$HOME/Library/Logs/sphragis.log"; do
	[ ! -f "$item" ] || mv "$item" "$trash/"
done

echo "Removed: the files are in the Trash."
echo "The desktop now shows the lock picture: choose another wallpaper in System Settings."
echo "Your configuration is still in ~/.config/sphragis."
