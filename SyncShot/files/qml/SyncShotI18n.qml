import QtQuick 2.0

Item {
    id: i18n
    visible: false

    property string langDir: "file:///fs/images/fmods_mods_data/syncshot/lang/"
    property string selectedLang: "auto"
    property var dict: ({})

readonly property var fallbackStrings: ({
        "settings_title": "SyncShot",
        "btn_reset": "Reset",

        "tab_capture": "Capture",
        "tab_storage": "Storage",
        "tab_general": "General",
        "tab_about": "About",

        "mode_label": "Capture mode",
        "mode_single": "Single",
        "mode_burst": "Burst",
        "delay_label": "Timer delay",
        "interval_label": "Burst interval",
        "count_label": "Shot count",
        "count_infinite": "∞",
        "btn_start_capture": "Start capture",
        "btn_cancel_capture": "Cancel / Stop",

        "status_title": "Live status",
        "status_idle": "Ready",
        "status_countdown": "Capture in",
        "status_capturing": "Capturing...",
        "status_burst_wait": "Next shot in",
        "status_done": "Capture saved",
        "status_cancelled": "Capture cancelled",
        "status_exported": "Moved to USB",
        "status_cleared": "Internal folder cleared",
        "status_deleted": "Capture deleted",
        "status_error_no_usb": "No writable USB drive detected.",
        "status_error_no_space": "Not enough free space on /fs/images.",
        "status_error_bin": "Screenshot binary failed or missing.",
        "status_error_timeout": "Daemon not responding. Reboot SYNC 3 after install.",
        "last_shot_label": "Last file",
        "no_shot_yet": "None yet",

        "dest_policy_label": "Save destination",
        "dest_usb_fallback": "USB + Fallback",
        "dest_usb_only": "USB only",
        "dest_internal_only": "Internal",
        "usb_trigger_label": "Auto-shoot on USB with syncshot.trigger",
        "usb_state_label": "USB drive",
        "usb_connected": "Connected",
        "usb_absent": "Not connected",
        "usb_captures_unit": "captures",
        "internal_count_label": "Internal captures",
        "free_space_label": "Free /fs/images",
        "action_export_usb": "Move internal captures to USB",
        "action_clear_internal": "Clear internal captures",
        "preview_label": "Last capture preview",
        "preview_unavailable": "Preview unavailable (file on USB or format unsupported)",
        "gallery_source_usb": "USB",
        "gallery_source_internal": "Internal",
        "long_press_hint": "Long press the image to delete it.",

        "language": "Language",
        "lang_auto": "Auto",
        "min_free_label": "Safety margin (/fs/images)",
        "prefix_label": "Filename prefix",
        "show_preview_label": "Show capture preview",

        "confirm_clear_title": "Clear internal folder?",
        "confirm_clear_msg": "All BMP screenshots stored in internal memory will be permanently deleted.",
        "confirm_delete_title": "Delete capture?",
        "confirm_delete_msg": "This screenshot will be permanently deleted:",
        "btn_cancel": "Cancel",
        "btn_confirm": "Delete",
        "msg_reset_done": "Settings reset to defaults.",
        "msg_working": "Processing...",

        "about_all": "Full README",
        "about_credits": "Credits",
        "about_daemon_active": "Daemon active",
        "about_daemon_inactive": "Daemon inactive",
        "about_binary_ok": "Native 800×480 BMP",
        "about_missing_readme": "README file not found in /fs/images/fmods_mods_data/syncshot/docs/."
    })

    function resolveCode() {
        if (selectedLang !== "" && selectedLang !== "auto") {
            return selectedLang.toLowerCase();
        }
        var loc = Qt.locale().name || "en";
        var shortCode = loc.split("_")[0].toLowerCase();
        return shortCode.length > 0 ? shortCode : "en";
    }

    function mergeInto(base, extra) {
        var out = {};
        var k;
        for (k in base) {
            if (base.hasOwnProperty(k)) out[k] = base[k];
        }
        if (extra) {
            for (k in extra) {
                if (extra.hasOwnProperty(k)) out[k] = extra[k];
            }
        }
        return out;
    }

    function loadLanguage(codeOverride) {
        if (typeof codeOverride === "string" && codeOverride !== "") {
            selectedLang = codeOverride;
        }
        var code = resolveCode();

        readJson(langDir + "en.json", function(enObj) {
            var baseDict = mergeInto(fallbackStrings, enObj);
            if (code === "en") {
                i18n.dict = baseDict;
                return;
            }
            readJson(langDir + code + ".json", function(localObj) {
                i18n.dict = mergeInto(baseDict, localObj);
            });
        });
    }

    function readJson(url, callback) {
        try {
            var xhr = new XMLHttpRequest();
            xhr.onreadystatechange = function() {
                if (xhr.readyState === XMLHttpRequest.DONE) {
                    var parsed = null;
                    if (xhr.status === 200 || xhr.status === 0) {
                        var raw = (xhr.responseText || "").trim();
                        if (raw.length > 0) {
                            try { parsed = JSON.parse(raw); } catch (e) {}
                        }
                    }
                    callback(parsed);
                }
            };
            xhr.open("GET", url);
            xhr.send();
        } catch (e) {
            callback(null);
        }
    }

    function t(key) {
        if (dict && dict.hasOwnProperty(key)) return dict[key];
        if (fallbackStrings.hasOwnProperty(key)) return fallbackStrings[key];
        return key;
    }
}
