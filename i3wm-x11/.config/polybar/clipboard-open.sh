#!/bin/bash
# Open xfce4-popup-clipman and move it just below the clipboard icon (far right of bar).
# Screen is 1366x768; bar is at top (~42pt). Icon is at far right.
# The clipboard manager window is ~442x551; place it right-aligned just below the bar.
xfce4-popup-clipman &
sleep 0.5
# Find the clipboard manager window (the large one)
WID=$(xdotool search --name "Clipman" 2>/dev/null | while read W; do
    GEO=$(xdotool getwindowgeometry "$W" 2>/dev/null)
    if echo "$GEO" | grep -q "Geometry: 4[0-9][0-9]x"; then
        echo "$W"
        break
    fi
done)
if [ -n "$WID" ]; then
    # Move window to just below the bar, right-aligned
    xdotool windowmove "$WID" 924 36
    # Raise it above the fullscreen browser (i3 doesn't manage this window)
    xdotool windowraise "$WID" 2>/dev/null
fi
