#!/bin/bash
# Build brightness-sync, install it to ~/.local/bin and start it as a LaunchAgent.
set -euo pipefail
cd "$(dirname "$0")"

LABEL=com.fivemeepo.brightness-sync
BIN="$HOME/.local/bin/brightness-sync"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
CONFIG_DIR="$HOME/.config/brightness-sync"
LOG="$HOME/Library/Logs/brightness-sync.log"

command -v m1ddc >/dev/null || { echo "m1ddc not found: brew install m1ddc" >&2; exit 1; }

swift build -c release
mkdir -p "$(dirname "$BIN")" "$CONFIG_DIR" "$(dirname "$PLIST")" "$(dirname "$LOG")"
install -m 755 .build/release/brightness-sync "$BIN"

if [[ ! -f "$CONFIG_DIR/config.json" ]]; then
  cat > "$CONFIG_DIR/config.json" <<JSON
{
  "displayUUID": "8C24C5CE-90F0-4B41-B53B-1E6EB1E7F09F",
  "m1ddcPath": "$(command -v m1ddc)",
  "points": [
    { "builtin": 0.00, "external": 10 },
    { "builtin": 0.45, "external": 35 },
    { "builtin": 0.80, "external": 95 },
    { "builtin": 1.00, "external": 100 }
  ],
  "pollInterval": 2.0,
  "rampInterval": 0.3,
  "deadband": 2,
  "maxStep": 4
}
JSON
  echo "wrote default config: $CONFIG_DIR/config.json"
  echo "  (set displayUUID to your monitor's UUID from: m1ddc display list)"
fi

cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>$BIN</string><string>run</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
PLIST

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "installed and started $LABEL — log: $LOG"
