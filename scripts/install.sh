#!/bin/bash
# Installs sphragis for the current user only. No sudo, nothing outside the home folder.
# Everything is built, signed and checked before the running copy is stopped.
set -euo pipefail
cd "$(dirname "$0")/.."

label=io.github.roccodebellis.sphragis
domain="gui/$(id -u)"
bin="$HOME/Library/Application Support/Sphragis/sphragis"
agent="$HOME/Library/LaunchAgents/$label.plist"
log="$HOME/Library/Logs/sphragis.log"
config="$HOME/.config/sphragis/config.json"
stage=$(mktemp -d) # macOS empties its temporary folder by itself

swift build -c release
cp .build/release/sphragis "$stage/new"
# Hardened runtime: other programs cannot load their code into this one.
codesign --force --sign - --identifier "$label" --options runtime "$stage/new"
[ -f "$config" ] || "$stage/new" init --config "$config"
"$stage/new" check --config "$config"

# plutil writes the paths, so a home folder with unusual characters stays valid XML.
plutil -create xml1 "$stage/new.plist"
plutil -insert Label -string "$label" "$stage/new.plist"
plutil -insert ProgramArguments -array "$stage/new.plist"
plutil -insert ProgramArguments.0 -string "$bin" "$stage/new.plist"
plutil -insert RunAtLoad -bool true "$stage/new.plist"
plutil -insert LimitLoadToSessionType -string Aqua "$stage/new.plist"
plutil -insert ProcessType -string Interactive "$stage/new.plist"
plutil -insert StandardErrorPath -string "$log" "$stage/new.plist"
plutil -lint -s "$stage/new.plist"

start() {
	local message=
	# bootout returns before the old copy is gone, so the first try can fail.
	for _ in 1 2 3 4 5; do
		if message=$(launchctl bootstrap "$domain" "$agent" 2>&1); then
			sleep 1
			[[ "$(launchctl print "$domain/$label" 2>/dev/null)" == *"state = running"* ]] && return 0
			message="it started and stopped at once: see $log"
			break
		fi
		sleep 1
	done
	echo "sphragis did not start: $message" >&2
	return 1
}

mkdir -p "$(dirname "$bin")" "$(dirname "$agent")" "$(dirname "$log")"
if [ -f "$bin" ] && [ -f "$agent" ]; then
	cp -p "$bin" "$stage/old"
	cp -p "$agent" "$stage/old.plist"
fi
launchctl bootout "$domain/$label" 2>/dev/null || true

if ! { install -m 700 "$stage/new" "$bin" && install -m 600 "$stage/new.plist" "$agent" && start; }; then
	launchctl bootout "$domain/$label" 2>/dev/null || true
	if [ -f "$stage/old" ]; then
		install -m 700 "$stage/old" "$bin"
		install -m 600 "$stage/old.plist" "$agent"
		start && echo "The version you had before is running again." >&2
	fi
	exit 1
fi

cat <<EOF

Installed and running. It will start at every login.
Configuration: $config  (after a change: make restart)

One step is yours: the lock screen shows the wallpaper, so make the picture and choose it.
  "$bin" wallpaper ~/Pictures/sphragis.png
  System Settings > Wallpaper > Add Photo
EOF
