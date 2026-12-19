#!/bin/bash
# Stop and remove the brightness-sync LaunchAgent and binary. Config is kept.
set -euo pipefail
LABEL=com.fivemeepo.brightness-sync
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist" "$HOME/.local/bin/brightness-sync"
echo "removed $LABEL (config kept in ~/.config/brightness-sync)"
