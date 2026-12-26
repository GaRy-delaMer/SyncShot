#!/bin/sh
PATH=/proc/boot:/bin:/usr/bin:/sbin:/usr/sbin:/fs/mp/bin:/fs/mp/usr/bin:/fs/rwdata/dev:$PATH

SCREENSHOT_BIN="/fs/mp/usr/bin/screenshot"
DATA_DIR="/fs/images/fmods_mods_data/syncshot"
CAPTURES_DIR="${DATA_DIR}/captures"
CONFIG_FILE="${DATA_DIR}/config.json"
CMD_FILE="${DATA_DIR}/cmd.txt"
STATUS_FILE="${DATA_DIR}/status.json"
STATUS_TMP="${DATA_DIR}/status.json.tmp"
PID_FILE="/tmp/syncshot_daemon.pid"
USB_TRIGGER_SEEN="/tmp/syncshot_usb_trigger_seen"

# Evite une double instance
if [ -f "$PID_FILE" ]; then
    OLD_PID=$(cat "$PID_FILE" 2>/dev/null)
    if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null; then
        exit 0
    fi
fi

mkdir -p /fs/images/fmods_mods_data "$DATA_DIR" "$CAPTURES_DIR" "${DATA_DIR}/lang" "${DATA_DIR}/docs" 2>/dev/null
chmod 755 /fs/images/fmods_mods_data "$DATA_DIR" "$CAPTURES_DIR" 2>/dev/null

[ -f "$CONFIG_FILE" ] || { echo "{}" > "$CONFIG_FILE"; chmod 644 "$CONFIG_FILE"; }
[ -f "$CMD_FILE" ] || { echo -n "idle" > "$CMD_FILE"; chmod 644 "$CMD_FILE"; }

echo "$$" > "$PID_FILE"

ST_SEQ=0
ST_STATE="idle"
ST_REMAIN=0
ST_INDEX=0
ST_TOTAL=0
ST_LAST_NAME=""
ST_LAST_PATH=""
ST_ERROR=""
TARGET_DIR=""
LAST_USB_SIG=""

json_escape() {
    echo "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

cfg_str() {
    KEY="$1"
    DEF="$2"
    VAL=""
    if [ -f "$CONFIG_FILE" ]; then
        VAL=$(tr -d '\r\n' < "$CONFIG_FILE" | sed -n 's/.*"'"$KEY"'"[ 	]*:[ 	]*"\([^"]*\)".*/\1/p')
    fi
    if [ -n "$VAL" ]; then
        echo "$VAL"
    else
        echo "$DEF"
    fi
}

cfg_val() {
    KEY="$1"
    DEF="$2"
    VAL=""
    if [ -f "$CONFIG_FILE" ]; then
        VAL=$(tr -d '\r\n' < "$CONFIG_FILE" | sed -n 's/.*"'"$KEY"'"[ 	]*:[ 	]*\([0-9a-zA-Z._-]*\).*/\1/p')
    fi
    if [ -n "$VAL" ]; then
        echo "$VAL"
    else
        echo "$DEF"
    fi
}

is_safe_prefix() {
    case "$1" in
        ""|*/*|*..*|*\\*|*" "*) return 1 ;;
        *) return 0 ;;
    esac
}

is_safe_filename() {
    case "$1" in
        ""|*/*|*..*|*\\*) return 1 ;;
        *.bmp|*.BMP|*.png|*.PNG) return 0 ;;
        *) return 1 ;;
    esac
}

get_avail_kb() {
    DF_RAW=$(df -k "$1" 2>/dev/null)
    IS_512=0
    if [ -z "$DF_RAW" ]; then
        DF_RAW=$(df "$1" 2>/dev/null)
        case "$DF_RAW" in
            *512-blocks*|*512\ blocks*) IS_512=1 ;;
        esac
    fi

    PREV=""
    FOUND=""
    for tok in $DF_RAW; do
        case "$tok" in
            *%)
                case "$PREV" in
                    ''|*[!0-9]*) ;;
                    *) FOUND="$PREV" ;;
                esac
                ;;
        esac
        PREV="$tok"
    done

    if [ "$IS_512" = "1" ]; then
        echo $((FOUND / 2))
    else
        echo "$FOUND"
    fi
}

get_avail_mb() {
    KB=$(get_avail_kb "/fs/images")
    echo $((KB / 1024))
}

format_kb_human() {
    KB="$1"
    MB=$((KB / 1024))
    if [ "$MB" -ge 1024 ]; then
        GB=$((MB / 1024))
        DEC=$(( (MB % 1024) * 10 / 1024 ))
        echo "${GB}.${DEC} GB"
    else
        echo "${MB} MB"
    fi
}

count_dir_shots() {
    CNT=0
    for f in "$1"/*.bmp "$1"/*.BMP "$1"/*.png "$1"/*.PNG; do
        [ -f "$f" ] || continue
        CNT=$((CNT + 1))
    done
    echo "$CNT"
}

count_usb_shots() {
    USB_MNT="$1"
    CNT=0
    if [ -d "${USB_MNT}/SyncShot" ]; then
        C1=$(count_dir_shots "${USB_MNT}/SyncShot")
        CNT=$((CNT + C1))
    fi
    if [ -d "${USB_MNT}/screenshots" ]; then
        C2=$(count_dir_shots "${USB_MNT}/screenshots")
        CNT=$((CNT + C2))
    fi
    echo "$CNT"
}

find_usb_mount() {
    for u in /fs/usb0 /fs/usb1 /fs/usb2 /fs/usb3; do
        if [ -d "$u" ]; then
            PROBE="${u}/.syncshot_rw_probe"
            if touch "$PROBE" 2>/dev/null; then
                rm -f "$PROBE" 2>/dev/null
                echo "$u"
                return 0
            fi
        fi
    done
    echo ""
    return 1
}

get_usb_signature() {
    SIG=""
    for u in /fs/usb0 /fs/usb1 /fs/usb2 /fs/usb3; do
        [ -d "$u" ] && SIG="${SIG}${u};"
    done
    echo "$SIG"
}

ensure_internal_writable() {
    mkdir -p "$CAPTURES_DIR" 2>/dev/null || return 1
    PROBE="${CAPTURES_DIR}/.syncshot_rw_probe"
    if touch "$PROBE" 2>/dev/null; then
        rm -f "$PROBE" 2>/dev/null
        return 0
    fi
    return 1
}

write_status() {
    ST_SEQ=$((ST_SEQ + 1))
    USB_DIR=$(find_usb_mount)
    if [ -n "$USB_DIR" ]; then
        USB_CONN="true"
        USB_PORT=$(basename "$USB_DIR")
        USB_KB=$(get_avail_kb "$USB_DIR")
        USB_FREE_TXT=$(format_kb_human "$USB_KB")
        USB_CNT=$(count_usb_shots "$USB_DIR")
    else
        USB_CONN="false"
        USB_PORT=""
        USB_FREE_TXT=""
        USB_CNT=0
    fi

    INT_CNT=$(count_dir_shots "$CAPTURES_DIR")
    FREE_MB=$(get_avail_mb)

    ESC_NAME=$(json_escape "$ST_LAST_NAME")
    ESC_PATH=$(json_escape "$ST_LAST_PATH")
    ESC_ERR=$(json_escape "$ST_ERROR")
    ESC_USB=$(json_escape "$USB_DIR")
    ESC_PORT=$(json_escape "$USB_PORT")
    ESC_USBFREE=$(json_escape "$USB_FREE_TXT")

    cat > "$STATUS_TMP" <<EOF
{"seq":${ST_SEQ},"state":"${ST_STATE}","remaining":${ST_REMAIN},"shotIndex":${ST_INDEX},"shotTotal":${ST_TOTAL},"lastName":"${ESC_NAME}","lastPath":"${ESC_PATH}","error":"${ESC_ERR}","usbConnected":${USB_CONN},"usbPath":"${ESC_USB}","usbPort":"${ESC_PORT}","usbFreeText":"${ESC_USBFREE}","usbCount":${USB_CNT},"internalCount":${INT_CNT},"freeMb":${FREE_MB},"daemonPid":$$}
EOF
    chmod 644 "$STATUS_TMP"
    mv -f "$STATUS_TMP" "$STATUS_FILE"
}

read_cmd() {
    if [ -f "$CMD_FILE" ]; then
        tr -d '\r\n' < "$CMD_FILE"
    else
        echo "idle"
    fi
}

clear_cmd() {
    echo -n "idle" > "$CMD_FILE"
    chmod 644 "$CMD_FILE"
}

resolve_target_dir() {
    TARGET_DIR=""
    POLICY=$(cfg_val "destPolicy" "0")
    MIN_FREE=$(cfg_val "minFreeMb" "150")
    case "$MIN_FREE" in
        ''|*[!0-9]*) MIN_FREE=150 ;;
    esac

    USB_MNT=$(find_usb_mount)

    if [ "$POLICY" = "1" ]; then
        if [ -n "$USB_MNT" ]; then
            CAND="${USB_MNT}/SyncShot"
            if mkdir -p "$CAND" 2>/dev/null; then
                TARGET_DIR="$CAND"
                return 0
            fi
        fi
        ST_ERROR="no_usb"
        return 1
    elif [ "$POLICY" = "2" ]; then
        if ! ensure_internal_writable; then
            ST_ERROR="no_space"
            return 1
        fi
        FREE_NOW=$(get_avail_mb)
        if [ "$FREE_NOW" -le "$MIN_FREE" ]; then
            ST_ERROR="no_space"
            return 1
        fi
        TARGET_DIR="$CAPTURES_DIR"
        return 0
    else
        if [ -n "$USB_MNT" ]; then
            CAND="${USB_MNT}/SyncShot"
            if mkdir -p "$CAND" 2>/dev/null; then
                TARGET_DIR="$CAND"
                return 0
            fi
        fi
        if ! ensure_internal_writable; then
            ST_ERROR="no_usb"
            return 1
        fi
        FREE_NOW=$(get_avail_mb)
        if [ "$FREE_NOW" -le "$MIN_FREE" ]; then
            ST_ERROR="no_space"
            return 1
        fi
        TARGET_DIR="$CAPTURES_DIR"
        return 0
    fi
}

take_one_shot() {
    if [ ! -f "$SCREENSHOT_BIN" ]; then
        ST_ERROR="bin_error"
        return 1
    fi

    resolve_target_dir || return 1

    PREFIX=$(cfg_str "filePrefix" "SyncShot")
    is_safe_prefix "$PREFIX" || PREFIX="SyncShot"

    TS=$(date +"%Y%m%d_%H%M%S")
    OUT_FILE="${TARGET_DIR}/${PREFIX}_${TS}.bmp"
    if [ -f "$OUT_FILE" ]; then
        IDX=1
        while true; do
            if [ "$IDX" -lt 10 ]; then SUF="0${IDX}"; else SUF="${IDX}"; fi
            CAND="${TARGET_DIR}/${PREFIX}_${TS}_${SUF}.bmp"
            if [ ! -f "$CAND" ]; then
                OUT_FILE="$CAND"
                break
            fi
            IDX=$((IDX + 1))
        done
    fi

    ST_STATE="capturing"
    ST_ERROR=""
    write_status

    "$SCREENSHOT_BIN" -filename="$OUT_FILE" >/dev/null 2>&1
    RC=$?
    sync

    if [ "$RC" -eq 0 ] && [ -s "$OUT_FILE" ]; then
        ST_LAST_NAME=$(basename "$OUT_FILE")
        ST_LAST_PATH="$OUT_FILE"
        ST_ERROR=""
        return 0
    else
        rm -f "$OUT_FILE" 2>/dev/null
        ST_ERROR="bin_error"
        return 1
    fi
}

wait_with_cancel() {
    SECS="$1"
    WAIT_STATE="$2"
    while [ "$SECS" -gt 0 ]; do
        CUR_CMD=$(read_cmd)
        if [ "$CUR_CMD" = "cancel" ]; then
            clear_cmd
            return 1
        fi
        ST_STATE="$WAIT_STATE"
        ST_REMAIN="$SECS"
        write_status
        sleep 1
        SECS=$((SECS - 1))
    done
    ST_REMAIN=0
    return 0
}

run_capture_session() {
    MODE="$1"
    DELAY=$(cfg_val "initialDelay" "5")
    INTERVAL=$(cfg_val "burstInterval" "10")
    TOTAL=$(cfg_val "burstCount" "5")

    case "$DELAY" in ''|*[!0-9]*) DELAY=5 ;; esac
    case "$INTERVAL" in ''|*[!0-9]*) INTERVAL=10 ;; esac
    case "$TOTAL" in ''|*[!0-9]*) TOTAL=5 ;; esac

    if [ "$MODE" = "single" ]; then
        TOTAL=1
    fi

    ST_INDEX=0
    ST_TOTAL="$TOTAL"
    ST_ERROR=""

    if [ "$DELAY" -gt 0 ]; then
        if ! wait_with_cancel "$DELAY" "countdown"; then
            ST_STATE="cancelled"
            ST_REMAIN=0
            write_status
            return
        fi
    fi

    while true; do
        CUR_CMD=$(read_cmd)
        if [ "$CUR_CMD" = "cancel" ]; then
            clear_cmd
            ST_STATE="cancelled"
            ST_REMAIN=0
            write_status
            return
        fi

        ST_INDEX=$((ST_INDEX + 1))
        if ! take_one_shot; then
            ST_STATE="error"
            ST_REMAIN=0
            write_status
            return
        fi

        if [ "$TOTAL" -gt 0 ] && [ "$ST_INDEX" -ge "$TOTAL" ]; then
            ST_STATE="done"
            ST_REMAIN=0
            write_status
            return
        fi

        if ! wait_with_cancel "$INTERVAL" "burst_wait"; then
            ST_STATE="cancelled"
            ST_REMAIN=0
            write_status
            return
        fi
    done
}

export_internal_to_usb() {
    USB_MNT=$(find_usb_mount)
    if [ -z "$USB_MNT" ]; then
        ST_STATE="error"
        ST_ERROR="no_usb"
        write_status
        return
    fi

    DEST_DIR="${USB_MNT}/SyncShot"
    mkdir -p "$DEST_DIR" 2>/dev/null
    MOVED=0
    for f in "$CAPTURES_DIR"/*.bmp "$CAPTURES_DIR"/*.BMP; do
        [ -f "$f" ] || continue
        BNAME=$(basename "$f")
        if cp -f "$f" "${DEST_DIR}/${BNAME}" 2>/dev/null; then
            sync
            if [ -s "${DEST_DIR}/${BNAME}" ]; then
                rm -f "$f"
                MOVED=$((MOVED + 1))
                ST_LAST_NAME="$BNAME"
                ST_LAST_PATH="${DEST_DIR}/${BNAME}"
            fi
        fi
    done
    sync

    if [ "$MOVED" -gt 0 ]; then
        ST_STATE="exported"
        ST_ERROR=""
    else
        ST_STATE="idle"
        ST_ERROR=""
    fi
    write_status
}

clear_internal_shots() {
    rm -f "$CAPTURES_DIR"/*.bmp "$CAPTURES_DIR"/*.BMP 2>/dev/null
    sync
    ST_STATE="cleared"
    ST_ERROR=""
    case "$ST_LAST_PATH" in
        ${CAPTURES_DIR}/*)
            ST_LAST_NAME=""
            ST_LAST_PATH=""
            ;;
    esac
    write_status
}

delete_one_shot() {
    SRC="$1"
    FNAME="$2"
    if ! is_safe_filename "$FNAME"; then
        return
    fi

    TARGET_PATH=""
    if [ "$SRC" = "internal" ]; then
        TARGET_PATH="${CAPTURES_DIR}/${FNAME}"
    elif [ "$SRC" = "usb" ]; then
        USB_MNT=$(find_usb_mount)
        [ -n "$USB_MNT" ] && TARGET_PATH="${USB_MNT}/SyncShot/${FNAME}"
    fi

    if [ -n "$TARGET_PATH" ] && [ -f "$TARGET_PATH" ]; then
        rm -f "$TARGET_PATH" 2>/dev/null
        sync
        ST_STATE="deleted"
        ST_ERROR=""
        if [ "$ST_LAST_PATH" = "$TARGET_PATH" ]; then
            ST_LAST_NAME=""
            ST_LAST_PATH=""
        fi
        write_status
    fi
}

LAST_USB_SIG=$(get_usb_signature)
write_status

while true; do
    CMD=$(read_cmd)

    if [ "$CMD" != "idle" ] && [ -n "$CMD" ]; then
        clear_cmd
        case "$CMD" in
            capture:single)
                run_capture_session "single"
                ;;
            capture:burst)
                run_capture_session "burst"
                ;;
            cancel)
                ST_STATE="idle"
                ST_REMAIN=0
                ST_ERROR=""
                write_status
                ;;
            export_usb)
                export_internal_to_usb
                ;;
            clear_internal)
                clear_internal_shots
                ;;
            refresh)
                write_status
                ;;
            del_shot:*)
                REST=${CMD#del_shot:}
                SRC=${REST%%:*}
                TARGET=${REST#*:}
                if [ "$SRC" != "$REST" ]; then
                    delete_one_shot "$SRC" "$TARGET"
                fi
                ;;    
        esac
    fi

    CUR_USB_SIG=$(get_usb_signature)
    if [ "$CUR_USB_SIG" != "$LAST_USB_SIG" ]; then
        LAST_USB_SIG="$CUR_USB_SIG"
        write_status
    fi

    if [ -n "$CUR_USB_SIG" ]; then
        USB_TRIG_ON=$(cfg_val "usbTrigger" "false")
        if [ "$USB_TRIG_ON" = "true" ] && [ ! -f "$USB_TRIGGER_SEEN" ]; then
            USB_MNT=$(find_usb_mount)
            if [ -n "$USB_MNT" ]; then
                if [ -f "${USB_MNT}/syncshot.trigger" ] || [ -f "${USB_MNT}/SyncShot/syncshot.trigger" ]; then
                    touch "$USB_TRIGGER_SEEN"
                    sleep 2
                    run_capture_session "single"
                fi
            fi
        fi
    else
        [ -f "$USB_TRIGGER_SEEN" ] && rm -f "$USB_TRIGGER_SEEN"
    fi

    sleep 1
done
