#!/bin/sh
# Run mac-to-tv as a background service of your account (macOS: launchd agent, Linux: systemd user service).
#
#   ./service.sh install [movies_folder]   start now, at every login, and restart if it crashes
#   ./service.sh uninstall                 stop and remove the service
#   ./service.sh status                    is it running?
#   ./service.sh logs                      follow server.log
#   ./service.sh print [movies_folder]     print the service file without installing it
#
# While it runs, the server keeps the computer awake when it is plugged in (by itself: `caffeinate`, `systemd-inhibit`).
# Nothing else is changed: on battery, or with the lid closed, it sleeps as usual and the server pauses until it wakes.
set -eu

DIR=$(cd "$(dirname "$0")" && pwd)
OS=$(uname -s)
case "$OS" in
  Darwin)
    LABEL=com.mac-to-tv
    FILE="$HOME/Library/LaunchAgents/$LABEL.plist"
    TARGET="gui/$(id -u)"
    ;;
  Linux)
    LABEL=mac-to-tv
    FILE="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$LABEL.service"
    command -v systemctl >/dev/null || { echo "This needs systemd. Without it, start 'make lan' your own way." >&2; exit 1; }
    ;;
  *) echo "macOS and Linux only" >&2; exit 1 ;;
esac

plist() {
  python=$(command -v python3) || { echo "python3 not found" >&2; exit 1; }
  folder=""
  [ $# -gt 0 ] && folder="    <string>$(cd "$1" && pwd)</string>"
  cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>
    <string>$python</string><string>$DIR/server.py</string><string>--lan</string>
$folder
  </array>
  <key>WorkingDirectory</key><string>$DIR</string>
  <!-- launchd starts with a bare PATH: add Homebrew so yt-dlp and ffmpeg are found -->
  <key>EnvironmentVariables</key><dict>
    <key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>10</integer>
  <key>StandardOutPath</key><string>$DIR/server.log</string>
  <key>StandardErrorPath</key><string>$DIR/server.log</string>
</dict></plist>
EOF
}

# systemd gives a meaning to % and $ in a command
escape() { printf '%s' "$1" | sed 's/[\\"]/\\&/g; s/%/%%/g; s/\$/$$/g'; }

unit() {
  python=$(command -v python3) || { echo "python3 not found" >&2; exit 1; }
  folder=""
  [ $# -gt 0 ] && folder=" \"$(escape "$(cd "$1" && pwd)")\""
  cat <<EOF
[Unit]
Description=mac-to-tv

[Service]
ExecStart="$(escape "$python")" "$(escape "$DIR/server.py")" --lan$folder
# systemd starts with a bare PATH: add the folder where uv and pipx put yt-dlp
Environment="PATH=%h/.local/bin:/usr/local/bin:/usr/bin:/bin"
Restart=always
RestartSec=10
StandardOutput=append:$(printf '%s' "$DIR/server.log" | sed 's/%/%%/g')
StandardError=inherit

[Install]
WantedBy=default.target
EOF
}

service_file() { if [ "$OS" = Darwin ]; then plist "$@"; else unit "$@"; fi; }

stop() {
  if [ "$OS" = Darwin ]; then launchctl bootout "$TARGET/$LABEL" 2>/dev/null || true
  else systemctl --user disable --now "$LABEL" 2>/dev/null || true; fi
}

case "${1:-}" in
  install)
    shift
    [ $# -eq 0 ] || [ -d "$1" ] || { echo "No such folder: $1" >&2; exit 1; }
    mkdir -p "$(dirname "$FILE")"
    stop
    service_file "$@" > "$FILE"
    if [ "$OS" = Darwin ]; then launchctl bootstrap "$TARGET" "$FILE"
    else systemctl --user daemon-reload; systemctl --user enable --now "$LABEL"; fi
    sleep 3
    echo "Installed. It starts at login and restarts by itself. Addresses:"
    grep '→' "$DIR/server.log" | tail -3 || echo "(not started yet: ./service.sh logs)"
    ;;
  uninstall)
    stop
    rm -f "$FILE"
    [ "$OS" = Darwin ] || systemctl --user daemon-reload
    echo "Removed."
    ;;
  status)
    if [ ! -f "$FILE" ]; then echo "Not installed."
    elif [ "$OS" = Darwin ]; then
      launchctl print "$TARGET/$LABEL" 2>/dev/null | grep -E '^\s*(state|pid|last exit code) =' || echo "Not running."
    else systemctl --user show "$LABEL" -p ActiveState -p MainPID -p ExecMainStatus; fi
    ;;
  logs)
    tail -n 30 -f "$DIR/server.log"
    ;;
  print|plist)
    shift
    service_file "$@"
    ;;
  *)
    sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
    ;;
esac
