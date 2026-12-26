#!/bin/sh

SCREENSHOT_BIN="/fs/mp/usr/bin/screenshot"
OUT_DIR="/fs/usb0/screenshots"
POPUP="/tmp/popup.txt"

FIRST_DELAY=8
INTERVAL=10
MAX_SHOTS=20

mkdir -p "$OUT_DIR"

echo "SyncShot ON: tap OK, 1 shot / ${INTERVAL}s. Unplug USB to stop." > "$POPUP"
/fs/rwdata/dev/utserviceutility popup "$POPUP"

(
    sleep "$FIRST_DELAY"
    COUNT=0

    while [ -e /fs/usb0 ] && [ "$COUNT" -lt "$MAX_SHOTS" ]; do
        COUNT=$((COUNT + 1))
        TS=$(date +"%Y%m%d_%H%M%S")
        OUT_FILE="${OUT_DIR}/sync3_${TS}_${COUNT}.bmp"

        "$SCREENSHOT_BIN" -filename="$OUT_FILE" >/dev/null 2>&1
        sync

        sleep "$INTERVAL"
    done
) &

exit 0