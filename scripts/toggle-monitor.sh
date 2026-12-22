#!/usr/bin/env bash
set -euo pipefail

# Monitor Layout Toggle Script
# Dual:   DP-4 (1920x1080@144 primary) pos 0x1080  +  HDMI-0 (2560x1080) pos -320x0
# Single: DP-4 (1920x1080@144 primary) pos 0x0      +  HDMI-0 --off

POLYBAR_LAUNCH="$HOME/.config/polybar/launch.sh"

usage() {
    echo "Usage: $(basename "$0") [--single | --dual]"
    echo "Toggle between single and dual monitor layout."
    echo "If no flag is given, automatically toggles based on current state."
    exit 1
}

[[ $# -gt 1 ]] && usage

case "${1:---toggle}" in
    --single) TARGET="single" ;;
    --dual)   TARGET="dual" ;;
    --toggle) TARGET="" ;;
    *)        usage ;;
esac

# Detect current state: is HDMI-0 enabled (has a resolution)?
if xrandr | grep -qE "^HDMI-0 connected [0-9]"; then
    CURRENT="dual"
else
    CURRENT="single"
fi

# Decide target if toggling
if [[ -z "$TARGET" ]]; then
    if [[ "$CURRENT" == "dual" ]]; then
        TARGET="single"
    else
        TARGET="dual"
    fi
fi

# Skip if already in requested mode
if [[ "$CURRENT" == "$TARGET" ]]; then
    echo "[*] Already in $TARGET monitor layout — no xrandr change needed"
else
    echo "[*] Switching to $TARGET monitor layout..."
    if [[ "$TARGET" == "single" ]]; then
        xrandr --output HDMI-0 --off --output DP-4 --mode 1920x1080 --rate 144 --primary --pos 0x0
    else
        xrandr --output DP-4 --mode 1920x1080 --rate 144 --primary --pos 0x1080 --output HDMI-0 --mode 2560x1080 --pos -320x0
    fi
fi

# Restart polybar
echo "[*] Restarting polybar..."
killall polybar 2>/dev/null || true
sleep 0.5
if [[ -f "$POLYBAR_LAUNCH" ]]; then
    bash "$POLYBAR_LAUNCH"
else
    echo "[!] Warning: $POLYBAR_LAUNCH not found — polybar not restarted"
fi

echo "[*] Done — $TARGET monitor layout active"
