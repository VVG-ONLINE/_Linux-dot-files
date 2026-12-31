#!/usr/bin/env bash
# Clipboard picker via rofi — replaces the broken xfce4-popup-clipman popup
# (upstream bug: popup window created but never mapped).
# Reads history from xfce4-clipman's textsrc, shows rofi menu, copies on select.
set -u
DB="$HOME/.cache/xfce4/clipman/textsrc"
[ -f "$DB" ] || exit 0

TMP_LIST=$(mktemp /tmp/cliprofi-list.XXXXXX)
trap 'rm -f "$TMP_LIST"' EXIT

# Parse textsrc: entries are ';'-separated with backslash escapes (\; \\ \n \s)
python3 - "$DB" > "$TMP_LIST" <<'PYEOF'
import sys
raw = open(sys.argv[1], encoding="utf-8", errors="replace").read()
payload = None
for line in raw.splitlines():
    if line.startswith("texts="):
        payload = line[6:]
        break
if payload is None:
    sys.exit(0)
entries, cur, i = [], [], 0
while i < len(payload):
    ch = payload[i]
    if ch == "\\" and i + 1 < len(payload):
        cur.append(ch); cur.append(payload[i + 1]); i += 2; continue
    if ch == ";":
        entries.append("".join(cur)); cur = []; i += 1; continue
    cur.append(ch); i += 1
entries.append("".join(cur))

def unesc(s):
    return s.replace("\\n", "\n").replace("\\s", " ").replace("\\;", ";").replace("\\\\", "\\")

seen, n = set(), 0
for e in entries:
    t = unesc(e).strip()
    if not t or t in seen:
        continue
    seen.add(t)
    flat = " ".join(t.split())
    prev = flat if len(flat) <= 88 else flat[:85] + "..."
    print(f"{n:03d}  {prev}")
    n += 1
PYEOF

[ -s "$TMP_LIST" ] || exit 0

SEL=$(rofi -dmenu -i -p "clipboard" -lines 12 -width 60 < "$TMP_LIST") || exit 0
[ -n "$SEL" ] || exit 0

IDX=${SEL%%[!0-9]*}
[ -n "$IDX" ] || exit 0

# Print the full (unescaped) text for the chosen index
FULL=$(python3 - "$DB" "$IDX" <<'PYEOF'
import sys
raw = open(sys.argv[1], encoding="utf-8", errors="replace").read()
idx = int(sys.argv[2])
payload = None
for line in raw.splitlines():
    if line.startswith("texts="):
        payload = line[6:]
        break
if payload is None:
    sys.exit(0)
entries, cur, i = [], [], 0
while i < len(payload):
    ch = payload[i]
    if ch == "\\" and i + 1 < len(payload):
        cur.append(ch); cur.append(payload[i + 1]); i += 2; continue
    if ch == ";":
        entries.append("".join(cur)); cur = []; i += 1; continue
    cur.append(ch); i += 1
entries.append("".join(cur))

def unesc(s):
    return s.replace("\\n", "\n").replace("\\s", " ").replace("\\;", ";").replace("\\\\", "\\")

seen, n = set(), 0
for e in entries:
    t = unesc(e).strip()
    if not t or t in seen:
        continue
    seen.add(t)
    if n == idx:
        sys.stdout.write(t)
        break
    n += 1
PYEOF
)

[ -n "$FULL" ] || exit 0

# Copy to clipboard (prefer xclip, fall back to typing into focused window)
if command -v xclip >/dev/null 2>&1; then
    printf '%s' "$FULL" | xclip -selection clipboard
elif command -v xsel >/dev/null 2>&1; then
    printf '%s' "$FULL" | xsel --clipboard --input
else
    xdotool type --clearmodifiers --delay 2 -- "$FULL"
fi