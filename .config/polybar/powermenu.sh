#!/usr/bin/env bash
# Power menu via rofi (used by polybar power module)
SEL=$(printf 'Lock\nLogout\nReboot\nShutdown' | rofi -dmenu -i -p "power" -lines 4 -width 22) || exit 0
case "$SEL" in
    Lock)     i3lock ;;
    Logout)   i3-msg exit ;;
    Reboot)   systemctl reboot ;;
    Shutdown) systemctl poweroff ;;
esac