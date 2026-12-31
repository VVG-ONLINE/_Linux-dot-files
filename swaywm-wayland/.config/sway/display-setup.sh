#!/usr/bin/env bash
# Display setup for Sway — ensure connected outputs are enabled.
# Sway already picks each output's preferred mode; no hardcoded resolutions.
# Layout: laptop panel at the origin, externals stacked to its right.

outputs=$(swaymsg -t get_outputs | jq -r '.[] | select(.active) | .name')
if [[ -z "$outputs" ]]; then
    exit 0
fi

for out in $outputs; do
    swaymsg output "$out" enable 2>/dev/null || true
done

primary=$(echo "$outputs" | grep -E '^(eDP|LVDS|DSI)' | head -1)
[[ -z "$primary" ]] && primary=$(echo "$outputs" | head -1)

# Position: primary at origin, externals stacked to the right
x=0
while read -r out; do
    if [[ "$out" == "$primary" ]]; then
        swaymsg output "$out" position 0 0
    else
        swaymsg output "$out" position "$x" 0
        w=$(swaymsg -t get_outputs | jq -r --arg n "$out" '.[] | select(.name == $n) | .rect.width // 0')
        x=$((x + ${w:-0}))
    fi
done <<< "$outputs"
