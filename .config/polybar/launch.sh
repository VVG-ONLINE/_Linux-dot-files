#!/bin/bash
# Launch polybar (prefers source-built binary with tray support)
killall -q polybar

while pgrep -u $UID -x polybar >/dev/null; do sleep 1; done

PB="$HOME/.local/bin/polybar"
[ -x "$PB" ] || PB=polybar

setsid nohup "$PB" top >/tmp/polybar.log 2>&1 </dev/null &

echo "Polybar launched ($PB)..."