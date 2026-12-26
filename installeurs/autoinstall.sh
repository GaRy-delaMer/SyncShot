#!/bin/sh

MODNAME="SYNCSHOT"
FANCYNAME="SyncShot"
VERSION="1.0"

PATH=/fs/rwdata/dev:$PATH

USB_DIR="/fs/usb0/SyncMyMod"
FILES_DIR="${USB_DIR}/files"
QML_SRC="${FILES_DIR}/qml"
SCRIPT_SRC="${FILES_DIR}/scripts/syncshot_daemon.sh"
LANG_SRC="${FILES_DIR}/lang"
DOCS_SRC="${FILES_DIR}/docs"
ICON_NIGHT_SRC="${FILES_DIR}/icons/syncshot_icon.png"
ICON_DAY_SRC="${FILES_DIR}/icons/syncshot_icon_day.png"

INSTALLED_MODS="/fs/mp/etc/installed_mods.txt"
CORE_DIR="/fs/mp/fordhmi/qml/mods/syncshot"
CUSTOM_DIR="/fs/mp/fordhmi/qml/hmisettings/customsettings"
DATA_DIR="/fs/images/fmods_mods_data/syncshot"
CAPTURES_DIR="${DATA_DIR}/captures"
DAEMON="/fs/mp/scripts/syncshot_daemon.sh"
STARTUP="/fs/mp/scripts/startup_gf.sh"
SCREENSHOT_BIN="/fs/mp/usr/bin/screenshot"

DISPLAY=/fs/tmpfs/status
POPUP=/tmp/popup.txt

output() { echo "${1}" > "$DISPLAY"; sleep "${2}"; }
progress() { echo "PROGRESS ${1}" > "$DISPLAY"; }
displayMessage() { echo "${1}" > "$POPUP"; utserviceutility popup "$POPUP"; exit 0; }

installationTerminated() {
    IMG_STATUS="${1:-completed}"
    IMG_FILE="${USB_DIR}/installation_${IMG_STATUS}.png"
    if [ -f "$IMG_FILE" ]; then
        slay APP_SUM
        slay -s 9 NAV_Manager
        slay -s 9 fordhmi
        slay HMI_AL
        slay instutility
        display_image -file="$IMG_FILE" -display=2 &
        while [ -e /fs/usb0 ]; do sleep 1; done
        shutdown
    else
        output "Done! Remove USB to reboot." 3
        while [ -e /fs/usb0 ]; do sleep 1; done
        output "REBOOT" 2
        shutdown 2>/dev/null || /fs/rwdata/dev/utserviceutility reboot 2>/dev/null
    fi
    exit 0
}

# Compatible MODS_TOOLS et FMODS_TOOLS
if ! grep -qE "MODS_TOOLS|FMODS_TOOLS" /fs/rwdata/dev/mods_tools.txt; then
    displayMessage "FMods Tools not found. Installation aborted."
fi
chmod a+x /fs/rwdata/dev/*

instutility &
sleep 2

output "DEV ${FANCYNAME} v${VERSION}" 2
progress 5

# ---------------- AUTO-BASCULE : DESINSTALLATION ----------------
if [ -f "$INSTALLED_MODS" ] && grep -qx "$MODNAME" "$INSTALLED_MODS"; then
    output "${FANCYNAME} detected. Uninstalling in 6s (remove USB to cancel)..." 1
    for sec in 5 4 3 2 1; do
        if [ ! -e /fs/usb0 ]; then
            output "Uninstall cancelled." 2
            exit 0
        fi
        output "Uninstalling in ${sec}s... (remove USB to cancel)" 1
    done

    progress 20
    output "Stopping SyncShot daemon..." 1
    slay -f syncshot_daemon.sh 2>/dev/null
    rm -f /tmp/syncshot_daemon.pid

    progress 35
    output "Setting RW permissions..." 1
    remount_rw.sh
    sleep 1

    progress 55
    output "Removing SyncShot files..." 1
    rm -rf "$CORE_DIR"
    rm -f "${CUSTOM_DIR}/SyncShotSettings.qml" "$DAEMON"

    if [ -f "$STARTUP" ] && grep -q "syncshot_daemon.sh" "$STARTUP"; then
        grep -v "syncshot_daemon.sh" "$STARTUP" > /tmp/startup_gf.tmp
        if [ -s /tmp/startup_gf.tmp ]; then
            mv -f /tmp/startup_gf.tmp "$STARTUP"
        else
            echo "#!/bin/sh" > "$STARTUP"
            rm -f /tmp/startup_gf.tmp
        fi
        chmod 755 "$STARTUP"
    fi

    rm -f /fs/mp/fordhmi/qml/themes/ford-MY20/icons/night/40x40/mods/syncshot_icon_*.png
    rm -f /fs/mp/fordhmi/qml/themes/ford-MY20/icons/day/40x40/mods/syncshot_icon_*.png

    progress 75
    grep -vx "$MODNAME" "$INSTALLED_MODS" > /tmp/installed_mods.tmp
    mv -f /tmp/installed_mods.tmp "$INSTALLED_MODS"
    chmod 644 "$INSTALLED_MODS"

    progress 90
    output "Setting RO permissions..." 1
    remount_ro.sh
    sync; sync; sync

    progress 100
    output "${FANCYNAME} uninstalled. Remove USB stick to reboot." 1
    installationTerminated "uninstalled"
fi

# ---------------- INSTALLATION ----------------
progress 10
output "Checking prerequisites..." 1
if [ ! -d "$CUSTOM_DIR" ]; then
    output "ERROR: Custom Settings v1.1 not found." 2
    installationTerminated "aborted"
fi

if [ ! -f "$SCREENSHOT_BIN" ]; then
    output "ERROR: /fs/mp/usr/bin/screenshot missing." 2
    installationTerminated "aborted"
fi

if [ ! -f "${QML_SRC}/SyncShotConfig.qml" ] || [ ! -f "${QML_SRC}/SyncShotI18n.qml" ] || [ ! -f "${QML_SRC}/SyncShotSettings.qml" ] || [ ! -f "$SCRIPT_SRC" ]; then
    output "ERROR: Missing SyncShot files on USB stick." 2
    installationTerminated "aborted"
fi

progress 25
output "Setting RW permissions..." 1
remount_rw.sh
sleep 1

progress 40
output "Installing SyncShot QML core..." 1
mkdir -p /fs/mp/fordhmi/qml/mods "$CORE_DIR"
chmod 755 /fs/mp/fordhmi/qml/mods "$CORE_DIR"
cp -f "${QML_SRC}/SyncShotConfig.qml" "${CORE_DIR}/"
cp -f "${QML_SRC}/SyncShotI18n.qml" "${CORE_DIR}/"
chmod 644 "${CORE_DIR}"/*.qml

progress 55
output "Installing Custom Settings page & icons..." 1
cp -f "${QML_SRC}/SyncShotSettings.qml" "${CUSTOM_DIR}/"
chmod 644 "${CUSTOM_DIR}/SyncShotSettings.qml"

if [ -f "$ICON_NIGHT_SRC" ]; then
    ICON_NIGHT_DIR="/fs/mp/fordhmi/qml/themes/ford-MY20/icons/night/40x40/mods"
    ICON_DAY_DIR="/fs/mp/fordhmi/qml/themes/ford-MY20/icons/day/40x40/mods"
    mkdir -p "$ICON_NIGHT_DIR" "$ICON_DAY_DIR"
    DAY_SRC="$ICON_NIGHT_SRC"
    [ -f "$ICON_DAY_SRC" ] && DAY_SRC="$ICON_DAY_SRC"
    for st in active activepressed inactive selected selectedpressed; do
        cp -f "$ICON_NIGHT_SRC" "${ICON_NIGHT_DIR}/syncshot_icon_${st}.png"
        cp -f "$DAY_SRC" "${ICON_DAY_DIR}/syncshot_icon_${st}.png"
        chmod 644 "${ICON_NIGHT_DIR}/syncshot_icon_${st}.png" "${ICON_DAY_DIR}/syncshot_icon_${st}.png"
    done
fi

progress 70
output "Preparing /fs/images/fmods_mods_data/syncshot..." 1
mkdir -p /fs/images/fmods_mods_data "$DATA_DIR" "$CAPTURES_DIR" "${DATA_DIR}/lang" "${DATA_DIR}/docs"
chmod 755 /fs/images/fmods_mods_data "$DATA_DIR" "$CAPTURES_DIR" "${DATA_DIR}/lang" "${DATA_DIR}/docs"
[ -f "${DATA_DIR}/config.json" ] || { echo "{}" > "${DATA_DIR}/config.json"; chmod 644 "${DATA_DIR}/config.json"; }
[ -f "${DATA_DIR}/cmd.txt" ] || { echo -n "idle" > "${DATA_DIR}/cmd.txt"; chmod 644 "${DATA_DIR}/cmd.txt"; }

if [ -d "$LANG_SRC" ]; then
    cp -f "${LANG_SRC}"/*.json "${DATA_DIR}/lang/"
    chmod 644 "${DATA_DIR}/lang"/*.json
fi

if [ -d "$DOCS_SRC" ]; then
    cp -f "${DOCS_SRC}"/README*.md "${DATA_DIR}/docs/"
    chmod 644 "${DATA_DIR}/docs"/README*.md
fi

progress 82
output "Installing SyncShot background daemon..." 1
mkdir -p /fs/mp/scripts
cp -f "$SCRIPT_SRC" "$DAEMON"
chmod 755 "$DAEMON"

if [ ! -f "$STARTUP" ]; then
    echo "#!/bin/sh" > "$STARTUP"
    chmod 755 "$STARTUP"
fi
if ! grep -q "syncshot_daemon.sh" "$STARTUP"; then
    echo "${DAEMON} &" >> "$STARTUP"
    chmod 755 "$STARTUP"
fi

touch "$INSTALLED_MODS"
if ! grep -qx "$MODNAME" "$INSTALLED_MODS"; then
    echo "$MODNAME" >> "$INSTALLED_MODS"
    chmod 644 "$INSTALLED_MODS"
fi

progress 92
output "Setting RO permissions..." 1
remount_ro.sh
sync; sync; sync

progress 100
output "Installation completed. Remove USB stick to reboot." 1
installationTerminated "completed"
