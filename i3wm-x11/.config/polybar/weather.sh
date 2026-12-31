#!/usr/bin/env bash
# Weather for polybar: wttr.in condition icon + temp, 30-min cache.
# Condition text (%C) mapped to Nerd Font weather glyphs (U+E3xx, verified
# present in MesloLGLNerdFontMono-Regular.ttf cmap). Glyphs written as octal
# escapes because literal glyphs can be lost through editors/writes.
CACHE=/tmp/polybar-weather.txt
NOW=$(date +%s)
if [ -f "$CACHE" ]; then
    AGE=$((NOW - $(stat -c %Y "$CACHE")))
    if [ "$AGE" -lt 1800 ]; then
        cat "$CACHE"
        exit 0
    fi
fi

RAW=$(curl -s -m 4 'https://wttr.in/?format=%C|%t' 2>/dev/null | tr -d '\n')
COND=${RAW%%|*}
TEMP=${RAW##*|}

if [ -n "$TEMP" ] && [ -n "$COND" ] && [ "$TEMP" != "$RAW" ]; then
    LC=$(printf '%s' "$COND" | tr '[:upper:]' '[:lower:]')
    case "$LC" in
        *thunder*|*tstm*|*lightning*)      ICON='\356\214\217' ;;  # day_thunderstorm
        *hail*|*sleet*|*ice*|*freezing*)   ICON='\356\214\224' ;;  # hail
        *snow*|*blizzard*)                 ICON='\356\214\212' ;;  # day_snow
        *sprinkle*)                        ICON='\356\214\213' ;;  # day_sprinkle
        *rain*|*drizzle*|*shower*)         ICON='\356\214\210' ;;  # day_rain
        *fog*|*mist*|*haze*|*smoke*)       ICON='\356\214\223' ;;  # fog
        *partly*)                          ICON='\356\214\214' ;;  # day_sunny_overcast
        *cloud*|*overcast*)                ICON='\356\214\202' ;;  # day_cloudy
        *wind*|*gust*)                     ICON='\356\214\200' ;;  # day_cloudy_gusts
        *clear*|*sunny*)                   ICON='\356\214\215' ;;  # day_sunny
        *)                                 ICON='\356\214\202' ;;  # default: cloudy
    esac
    OUT=" $(printf "$ICON") $TEMP"
    printf '%s' "$OUT" > "$CACHE" 2>/dev/null || true
    printf '%s' "$OUT"
    exit 0
fi
# network failed: serve stale cache if any
[ -f "$CACHE" ] && cat "$CACHE"