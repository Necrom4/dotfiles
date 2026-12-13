PLIST="$HOME/Library/LaunchAgents/com.user.keyremap.plist"

cat >"$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.user.keyremap</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/bash</string>
        <string>${HOME}/.config/yadm/scripts/keyremap.sh</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
EOF

launchctl unload "$PLIST" 2>/dev/null
launchctl load "$PLIST"

cat <<'EOF'
One-time setup on each Mac: allow /bin/bash in System Settings →
Privacy & Security → Input Monitoring. Click +, press Command-Shift-G,
enter /bin/bash, and make sure its toggle is on.
Then sign out and back in to apply the key swap.
EOF

bash "$HOME/.config/yadm/scripts/keyremap.sh"
