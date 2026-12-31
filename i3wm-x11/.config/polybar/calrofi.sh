#!/usr/bin/env bash
# Rofi month-calendar for polybar datetime click.
# Usage: calrofi.sh [month_offset]  (negative = past, positive = future)
# NOTE: polybar passes click args literally (no shell) — sanitize, never trust $1.
OFFSET=${1:-0}
[[ "$OFFSET" =~ ^-?[0-9]+$ ]] || OFFSET=0

render() {
    python3 - "$OFFSET" <<'PYEOF'
import sys, calendar, datetime
off = int(sys.argv[1])
today = datetime.date.today()
y, m = today.year, today.month
# apply offset
m += off
while m < 1: m += 12; y -= 1
while m > 12: m -= 12; y += 1

lines = []
lines.append(f"{calendar.month_name[m]:>9} {y}")
lines.append("Mo Tu We Th Fr Sa Su")
cal = calendar.Calendar(firstweekday=0)
for week in cal.monthdatescalendar(y, m):
    row = []
    for d in week:
        if d.month != m:
            row.append("  ")
        elif d == today:
            row.append(f"[{d.day:02d}]")
        else:
            row.append(f" {d.day:02d} ")
    lines.append(" ".join(row).rstrip())
print("\n".join(lines))
PYEOF
}

while :; do
    MENU="‹ Prev month\n$(render)\nNext month ›"
    SEL=$(printf '%b\n' "$MENU" | rofi -dmenu -p "calendar" -lines 10 -width 34) || exit 0
    case "$SEL" in
        "‹ Prev month") OFFSET=$((OFFSET - 1)) ;;
        "Next month ›") OFFSET=$((OFFSET + 1)) ;;
        *) exit 0 ;;
    esac
done