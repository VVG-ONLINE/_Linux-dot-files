#!/usr/bin/env bash
# VVG clipboard history for Sway — wl-clipboard + rofi only.
#   watch : append the new selection (stdin) to the history file
#   pick  : rofi picker over history; copies the choice back to the clipboard
# Note: entries are line-based; internal newlines collapse to spaces.
HIST="$HOME/.cache/vvg/clip-history"

case "${1:-pick}" in
    watch)
        mkdir -p "$(dirname "$HIST")"
        text="$(cat)"
        [ -z "$text" ] && exit 0
        # collapse newlines/tabs so each entry stays on one line
        text="$(printf '%s' "$text" | tr '\n\t' '  ')"
        [ "$(tail -n 1 "$HIST" 2>/dev/null)" = "$text" ] && exit 0
        printf '%s\n' "$text" >> "$HIST"
        tail -n 100 "$HIST" > "$HIST.tmp" && mv "$HIST.tmp" "$HIST"
        ;;
    pick)
        [ -f "$HIST" ] || exit 0
        sel="$(tac "$HIST" | awk '!seen[$0]++' | rofi -dmenu -i -p "clipboard" -no-show-icons)" || exit 0
        [ -z "$sel" ] && exit 0
        printf '%s' "$sel" | wl-copy
        ;;
esac
