import QtQuick 2.0
import Qt.labs.folderlistmodel 2.1

import Hmi.Ford.Controls 1.0
import Hmi.Ford.Controls.Settings 1.0
import Hmi.Ford.Popups 1.0
import HmiGui 1.0
import HmiGuiFramework.Controls 1.0
import "../../mods/syncshot"

Item {
    id: root

    property string title: "SyncShot"
    property string icon: "mods/syncshot_icon"
    property var parentLoader: null

    property bool titleButton: true
    property string titleButtonText: i18n.t("btn_reset")

    // 0=Capture, 1=Stockage, 2=General, 3=A propos
    property int activeTab: 0

    // Etat live lu depuis status.json
    property int stSeq: -1
    property int initialSeq: -1
    property string stState: "idle"
    property int stRemaining: 0
    property int stShotIndex: 0
    property int stShotTotal: 0
    property string stLastName: ""
    property string stLastPath: ""
    property string stError: ""
    property bool stUsbConnected: false
    property string stUsbPath: ""
    property string stUsbPort: ""
    property string stUsbFreeText: ""
    property int stUsbCount: 0
    property int stInternalCount: 0
    property int stFreeMb: 0
    property bool daemonActive: false

    // Carrousel galerie : "auto" | "usb" | "internal"
    property string gallerySource: "auto"
    property int galleryIndex: 0

    property string localNotice: ""
    property bool confirmVisible: false
    property string confirmAction: "" // "clear_internal" | "delete_shot"
    property string deleteSource: ""
    property string deleteFileName: ""

    property string readmeRaw: ""
    property string readmeFilter: "all" // "all" | "credits"
    property string readmeHtml: ""

    readonly property bool isSessionRunning: (
        stState === "countdown" ||
        stState === "capturing" ||
        stState === "burst_wait"
    )

    readonly property string effectiveGallerySource: {
        if (gallerySource === "usb" && stUsbConnected && stUsbPath !== "") return "usb";
        if (gallerySource === "internal") return "internal";
        if (stUsbConnected && stUsbPath !== "" && stUsbCount > 0) return "usb";
        if (stInternalCount > 0) return "internal";
        if (stUsbConnected && stUsbPath !== "") return "usb";
        return "internal";
    }

    readonly property string galleryFolderPath: {
        if (effectiveGallerySource === "usb") {
            return (stUsbConnected && stUsbPath !== "") ? ("file://" + stUsbPath + "/SyncShot/") : "";
        }
        return cfg.capturesPath;
    }

    SyncShotConfig {
        id: cfg
        onConfigLoaded: {
            i18n.loadLanguage(cfg.language);
            if (root.activeTab === 3) {
                root.loadReadme();
            }
        }
    }

    SyncShotI18n {
        id: i18n
    }

    FolderListModel {
        id: langModel
        folder: cfg.langPath
        nameFilters: ["*.json"]
        showDirs: false
        sortField: FolderListModel.Name
    }

    FolderListModel {
        id: galleryModel
        folder: root.galleryFolderPath
        nameFilters: ["*.bmp", "*.BMP", "*.png", "*.PNG"]
        showDirs: false
        sortField: FolderListModel.Name
        sortReversed: true
        onCountChanged: {
            if (count <= 0) {
                root.galleryIndex = 0;
            } else if (root.galleryIndex >= count) {
                root.galleryIndex = count - 1;
            }
        }
    }

    onParentLoaderChanged: {
        if (parentLoader !== null) {
            root.daemonActive = false;
            root.stSeq = -1;
            root.initialSeq = -1;
            root.localNotice = "";
            root.galleryIndex = 0;
            cfg.load();
            root.pollStatus();
            root.sendCommand("refresh");
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.parentLoader !== null
        onTriggered: root.pollStatus()
    }

    function refreshGallery(keepIndex) {
        var savedIdx = keepIndex ? root.galleryIndex : 0;
        var target = root.galleryFolderPath;
        galleryModel.folder = "";
        galleryModel.folder = target;
        root.galleryIndex = savedIdx;
    }

    function currentGalleryFileName() {
        if (galleryModel.count <= 0) return "";
        var idx = galleryIndex;
        if (idx < 0 || idx >= galleryModel.count) idx = 0;
        var name = galleryModel.get(idx, "fileName");
        return name ? name : "";
    }

    function currentGalleryImageUrl() {
        var name = currentGalleryFileName();
        if (name === "" || galleryFolderPath === "") return "";
        return galleryFolderPath + name;
    }

    function prevGalleryImage() {
        if (galleryModel.count <= 1) return;
        galleryIndex = (galleryIndex - 1 + galleryModel.count) % galleryModel.count;
    }

    function nextGalleryImage() {
        if (galleryModel.count <= 1) return;
        galleryIndex = (galleryIndex + 1) % galleryModel.count;
    }

    function askClearInternal() {
        confirmAction = "clear_internal";
        deleteSource = "";
        deleteFileName = "";
        confirmVisible = true;
    }

    function askDeleteCurrentShot() {
        var fname = currentGalleryFileName();
        if (fname === "" || root.isSessionRunning) return;
        confirmAction = "delete_shot";
        deleteSource = root.effectiveGallerySource;
        deleteFileName = fname;
        confirmVisible = true;
    }

    function executeConfirmAction() {
        var act = confirmAction;
        var src = deleteSource;
        var fname = deleteFileName;
        confirmVisible = false;
        if (act === "clear_internal") {
            sendCommand("clear_internal");
        } else if (act === "delete_shot" && src !== "" && fname !== "") {
            sendCommand("del_shot:" + src + ":" + fname);
        }
    }

    function switchTab(idx) {
        activeTab = idx;
        localNotice = "";
        scrollArea.contentY = 0;
        if (idx === 1) {
            sendCommand("refresh");
            refreshGallery(false);
        } else if (idx === 3) {
            loadReadme();
        }
    }

    function onTitleButtonClicked() {
        cfg.resetDefaults();
        cfg.save();
        i18n.loadLanguage(cfg.language);
        if (root.activeTab === 3) {
            root.loadReadme();
        }
        localNotice = i18n.t("msg_reset_done");
    }

    function back() {
        if (confirmVisible) {
            confirmVisible = false;
            return;
        }
        if (parentLoader) {
            parentLoader.source = "";
            parentLoader.active = false;
        }
    }

    function sendCommand(cmd) {
        localNotice = "";
        try {
            var xhr = new XMLHttpRequest();
            xhr.open("PUT", cfg.cmdPath);
            xhr.send(cmd);
        } catch (e) {}
    }

    function pollStatus() {
        try {
            var xhr = new XMLHttpRequest();
            xhr.onreadystatechange = function() {
                if (xhr.readyState === XMLHttpRequest.DONE) {
                    if (xhr.status === 200 || xhr.status === 0) {
                        var raw = (xhr.responseText || "").trim();
                        if (raw.length > 0) {
                            try {
                                var st = JSON.parse(raw);
                                root.applyStatus(st);
                            } catch (e) {}
                        }
                    }
                }
            };
            xhr.open("GET", cfg.statusPath);
            xhr.send();
        } catch (e) {}
    }

    function applyStatus(st) {
        if (!st) return;
        var prevLast = stLastName;
        var prevState = stState;
        var prevUsb = stUsbConnected;

        if (typeof st.state === "string")         stState = st.state;
        if (typeof st.remaining === "number")     stRemaining = st.remaining;
        if (typeof st.shotIndex === "number")     stShotIndex = st.shotIndex;
        if (typeof st.shotTotal === "number")     stShotTotal = st.shotTotal;
        if (typeof st.lastName === "string")      stLastName = st.lastName;
        if (typeof st.lastPath === "string")      stLastPath = st.lastPath;
        if (typeof st.error === "string")         stError = st.error;
        if (typeof st.usbConnected === "boolean") stUsbConnected = st.usbConnected;
        if (typeof st.usbPath === "string")       stUsbPath = st.usbPath;
        if (typeof st.usbPort === "string")       stUsbPort = st.usbPort;
        if (typeof st.usbFreeText === "string")   stUsbFreeText = st.usbFreeText;
        if (typeof st.usbCount === "number")      stUsbCount = st.usbCount;
        if (typeof st.internalCount === "number") stInternalCount = st.internalCount;
        if (typeof st.freeMb === "number")        stFreeMb = st.freeMb;

        if (typeof st.seq === "number") {
            if (initialSeq < 0) {
                initialSeq = st.seq;
            } else if (st.seq !== initialSeq) {
                daemonActive = true;
            }
            stSeq = st.seq;
        }

        if (root.activeTab === 1) {
            if (stState !== prevState && stState === "deleted") {
                refreshGallery(true);
            } else if (stLastName !== prevLast || stUsbConnected !== prevUsb ||
                (stState !== prevState && (stState === "done" || stState === "exported" || stState === "cleared"))) {
                refreshGallery(false);
            }
        }
    }

    function usbDisplayPort() {
        if (stUsbPort === "usb0") return "USB 1 (/fs/usb0)";
        if (stUsbPort === "usb1") return "USB 2 (/fs/usb1)";
        if (stUsbPort === "usb2") return "USB 3 (/fs/usb2)";
        if (stUsbPort === "usb3") return "USB 4 (/fs/usb3)";
        return stUsbPath;
    }

    function statusDisplayText() {
        if (localNotice !== "") return localNotice;
        if (stState === "countdown") {
            return i18n.t("status_countdown") + " " + stRemaining + "s...";
        }
        if (stState === "capturing") {
            return i18n.t("status_capturing");
        }
        if (stState === "burst_wait") {
            var totalTxt = stShotTotal > 0 ? ("/" + stShotTotal) : "";
            return stShotIndex + totalTxt + " — " + i18n.t("status_burst_wait") + " " + stRemaining + "s";
        }
        if (stState === "done") {
            return i18n.t("status_done");
        }
        if (stState === "cancelled") {
            return i18n.t("status_cancelled");
        }
        if (stState === "exported") {
            return i18n.t("status_exported");
        }
        if (stState === "cleared") {
            return i18n.t("status_cleared");
        }
        if (stState === "deleted") {
            return i18n.t("status_deleted");
        }
        if (stState === "error") {
            if (stError === "no_usb") return i18n.t("status_error_no_usb");
            if (stError === "no_space") return i18n.t("status_error_no_space");
            return i18n.t("status_error_bin");
        }
        return i18n.t("status_idle");
    }

    function statusBadgeColor() {
        if (stState === "countdown" || stState === "capturing" || stState === "burst_wait") return "#FF9F0A";
        if (stState === "done" || stState === "exported") return "#2ECC71";
        if (stState === "error") return "#E74C3C";
        if (stState === "cancelled" || stState === "cleared" || stState === "deleted") return "#2E9BFF";
        return "#64748B";
    }

    function loadReadme() {
        var code = i18n.resolveCode().toUpperCase();
        var targetUrl = (code === "EN") ? (cfg.docsPath + "README.md") : (cfg.docsPath + "README_" + code + ".md");
        readTextFile(targetUrl, function(txt) {
            if (txt !== "" || code === "EN") {
                root.readmeRaw = txt;
                root.updateReadmeHtml();
            } else {
                readTextFile(cfg.docsPath + "README.md", function(enTxt) {
                    root.readmeRaw = enTxt;
                    root.updateReadmeHtml();
                });
            }
        });
    }

    function readTextFile(url, cb) {
        try {
            var xhr = new XMLHttpRequest();
            xhr.onreadystatechange = function() {
                if (xhr.readyState === XMLHttpRequest.DONE) {
                    if (xhr.status === 200 || xhr.status === 0) {
                        cb((xhr.responseText || "").trim());
                    } else {
                        cb("");
                    }
                }
            };
            xhr.open("GET", url);
            xhr.send();
        } catch (e) {
            cb("");
        }
    }

    function extractReadmeSection(md, filter) {
        if (!md || md.length === 0) return "";
        if (filter === "all") return md;

        var lines = md.split(/\r?\n/);
        var out = [];
        var inCredits = false;
        var i, line, low;

        for (i = 0; i < lines.length; i++) {
            line = lines[i];
            low = line.toLowerCase();

            if (filter === "credits") {
                if (line.indexOf("## ") === 0) {
                    if (inCredits) break;
                    if (low.indexOf("credit") !== -1 || low.indexOf("crédit") !== -1 || low.indexOf("danksag") !== -1) {
                        inCredits = true;
                        out.push(line);
                    }
                } else if (inCredits) {
                    out.push(line);
                }
            }
        }
        return out.length > 0 ? out.join("\n") : md;
    }

    function escapeHtml(s) {
        return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    function formatInlineMd(s) {
        var t = escapeHtml(s);
        t = t.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>");
        t = t.replace(/`([^`]+)`/g, "<font color='#81D4FA'>$1</font>");
        t = t.replace(/\*([^*]+)\*/g, "<i>$1</i>");
        return t;
    }

    function updateReadmeHtml() {
        var section = extractReadmeSection(root.readmeRaw, root.readmeFilter);
        if (section === "") {
            root.readmeHtml = "<font color='#CCCCCC'>" + escapeHtml(i18n.t("about_missing_readme")) + "</font>";
            return;
        }
        var lines = section.split(/\r?\n/);
        var html = [];
        var inCode = false;
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            var trimmed = line.replace(/^\s+/, "");
            if (trimmed.indexOf("![") === 0) continue;
            if (trimmed.indexOf("```") === 0) {
                inCode = !inCode;
                continue;
            }
            if (inCode) {
                html.push("<font color='#90CAF9'>" + escapeHtml(line) + "</font>");
                continue;
            }
            if (line.indexOf("# ") === 0) {
                html.push("<font color='#FFFFFF'><b>" + formatInlineMd(line.substring(2)) + "</b></font>");
            } else if (line.indexOf("## ") === 0) {
                html.push("<br/><font color='#2E9BFF'><b>" + formatInlineMd(line.substring(3)) + "</b></font>");
            } else if (trimmed.indexOf("- ") === 0 || trimmed.indexOf("* ") === 0) {
                var indent = (line.length - trimmed.length >= 2) ? "&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;" : "&nbsp;&nbsp;";
                html.push(indent + "• " + formatInlineMd(trimmed.substring(2)));
            } else if (trimmed === "") {
                html.push("");
            } else {
                html.push(formatInlineMd(line));
            }
        }
        root.readmeHtml = html.join("<br/>");
    }

    // ================= BARRE D'ONGLETS EN HAUT =================
    Item {
        id: tabBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 60

        Rectangle { anchors.fill: parent; color: "#66000000" }
        Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#33FFFFFF" }

        Row {
            anchors.centerIn: parent
            spacing: 14

            Repeater {
                model: [
                    { idx: 0, key: "tab_capture" },
                    { idx: 1, key: "tab_storage" },
                    { idx: 2, key: "tab_general" },
                    { idx: 3, key: "tab_about" }
                ]

                delegate: Rectangle {
                    width: 162
                    height: 44
                    radius: 8
                    color: root.activeTab === modelData.idx ? cfg.accentColor : "#252932"
                    border.color: root.activeTab === modelData.idx ? "#FFFFFF" : "#55FFFFFF"
                    border.width: root.activeTab === modelData.idx ? 2 : 1

                    Text {
                        anchors.centerIn: parent
                        text: i18n.t(modelData.key)
                        color: "white"
                        font.pixelSize: 20
                        font.bold: root.activeTab === modelData.idx
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.switchTab(modelData.idx)
                    }
                }
            }
        }
    }

    Flickable {
        id: scrollArea
        anchors.top: tabBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        enabled: !confirmVisible
        clip: true
        contentHeight: (root.activeTab === 0 ? tabCapture.height
                      : root.activeTab === 1 ? tabStorage.height
                      : root.activeTab === 2 ? tabGeneral.height
                      : tabAbout.height) + 30

        // ================= ONGLET 0 : CAPTURE =================
        Column {
            id: tabCapture
            width: scrollArea.width
            spacing: 8
            visible: root.activeTab === 0

            // Mode : Simple / Serie
            Item {
                width: tabCapture.width; height: 74
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: i18n.t("mode_label"); color: "white"; font.pixelSize: 25
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Repeater {
                        model: [i18n.t("mode_single"), i18n.t("mode_burst")]
                        delegate: Rectangle {
                            width: 145; height: 46; radius: 8
                            color: cfg.captureMode === index ? cfg.accentColor : "#2A2A2A"
                            border.color: cfg.captureMode === index ? "#FFFFFF" : "#66FFFFFF"
                            border.width: cfg.captureMode === index ? 2 : 1
                            Text { anchors.centerIn: parent; text: modelData; color: "white"; font.pixelSize: 20; font.bold: cfg.captureMode === index }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.isSessionRunning
                                onClicked: { cfg.captureMode = index; cfg.save(); }
                            }
                        }
                    }
                }
            }

            // Delai initial
            Item {
                width: tabCapture.width; height: 74
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: i18n.t("delay_label"); color: "white"; font.pixelSize: 25
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Repeater {
                        model: cfg.delayPresets
                        delegate: Rectangle {
                            width: 72; height: 46; radius: 8
                            color: cfg.initialDelay === modelData ? cfg.accentColor : "#2A2A2A"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text { anchors.centerIn: parent; text: modelData + "s"; color: "white"; font.pixelSize: 19; font.bold: cfg.initialDelay === modelData }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.isSessionRunning
                                onClicked: { cfg.initialDelay = modelData; cfg.save(); }
                            }
                        }
                    }
                }
            }

            // Intervalle serie
            Item {
                width: tabCapture.width; height: 74
                visible: cfg.captureMode === 1
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: i18n.t("interval_label"); color: "white"; font.pixelSize: 25
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Repeater {
                        model: cfg.intervalPresets
                        delegate: Rectangle {
                            width: 82; height: 46; radius: 8
                            color: cfg.burstInterval === modelData ? cfg.accentColor : "#2A2A2A"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text { anchors.centerIn: parent; text: modelData + "s"; color: "white"; font.pixelSize: 19; font.bold: cfg.burstInterval === modelData }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.isSessionRunning
                                onClicked: { cfg.burstInterval = modelData; cfg.save(); }
                            }
                        }
                    }
                }
            }

            // Quantite serie
            Item {
                width: tabCapture.width; height: 74
                visible: cfg.captureMode === 1
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: i18n.t("count_label"); color: "white"; font.pixelSize: 25
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Repeater {
                        model: cfg.burstPresets
                        delegate: Rectangle {
                            width: 72; height: 46; radius: 8
                            color: cfg.burstCount === modelData ? cfg.accentColor : "#2A2A2A"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: modelData === 0 ? i18n.t("count_infinite") : ("" + modelData)
                                color: "white"; font.pixelSize: 20; font.bold: cfg.burstCount === modelData
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.isSessionRunning
                                onClicked: { cfg.burstCount = modelData; cfg.save(); }
                            }
                        }
                    }
                }
            }

            // Bouton principal Demarrer / Annuler
            Item {
                width: tabCapture.width; height: 76
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width - 40
                    height: 58
                    radius: 10
                    color: root.isSessionRunning ? "#C62828" : cfg.accentColor
                    border.color: root.isSessionRunning ? "#FF8A80" : "#FFFFFF"
                    border.width: 2

                    Text {
                        anchors.centerIn: parent
                        text: root.isSessionRunning ? i18n.t("btn_cancel_capture") : i18n.t("btn_start_capture")
                        color: "white"
                        font.pixelSize: 24
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (root.isSessionRunning) {
                                root.sendCommand("cancel");
                            } else {
                                cfg.save();
                                root.sendCommand(cfg.captureMode === 1 ? "capture:burst" : "capture:single");
                            }
                        }
                    }
                }
            }

            // Carte d'etat live
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: tabCapture.width - 40
                height: 112
                radius: 12
                color: "#C0122138"
                border.color: "#5578A5D7"
                border.width: 1.4

                Column {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10

                    Row {
                        width: parent.width
                        spacing: 12
                        Rectangle {
                            width: 14; height: 14; radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.statusBadgeColor()
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: i18n.t("status_title") + " : " + root.statusDisplayText()
                            color: "white"
                            font.pixelSize: 21
                            font.bold: true
                        }
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideMiddle
                        color: "#B8C7DC"
                        font.pixelSize: 18
                        text: i18n.t("last_shot_label") + " : " + (root.stLastName !== "" ? root.stLastName : i18n.t("no_shot_yet"))
                    }
                }
            }
        }

        // ================= ONGLET 1 : STOCKAGE =================
        Column {
            id: tabStorage
            width: scrollArea.width
            spacing: 8
            visible: root.activeTab === 1

            // Politique de destination
            Item {
                width: tabStorage.width; height: 78
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: i18n.t("dest_policy_label"); color: "white"; font.pixelSize: 24
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Repeater {
                        model: [i18n.t("dest_usb_fallback"), i18n.t("dest_usb_only"), i18n.t("dest_internal_only")]
                        delegate: Rectangle {
                            width: Math.max(122, destLbl.implicitWidth + 24)
                            height: 46; radius: 8
                            color: cfg.destPolicy === index ? cfg.accentColor : "#2A2A2A"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text { id: destLbl; anchors.centerIn: parent; text: modelData; color: "white"; font.pixelSize: 18; font.bold: cfg.destPolicy === index }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { cfg.destPolicy = index; cfg.save(); }
                            }
                        }
                    }
                }
            }

            SettingsSwitch {
                text: i18n.t("usb_trigger_label")
                toggled: cfg.usbTrigger
                onToggleButtonClicked: { cfg.usbTrigger = !cfg.usbTrigger; cfg.save(); }
            }

            // Carte infos stockage live (USB port + espace + compteurs)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: tabStorage.width - 40
                height: 118
                radius: 12
                color: "#C0122138"
                border.color: "#5578A5D7"
                border.width: 1.4

                Column {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.stUsbConnected
                              ? (i18n.t("usb_state_label") + " : " + root.usbDisplayPort() + (root.stUsbFreeText !== "" ? ("   •   " + root.stUsbFreeText) : "") + "   •   " + root.stUsbCount + " " + i18n.t("usb_captures_unit"))
                              : (i18n.t("usb_state_label") + " : " + i18n.t("usb_absent"))
                        color: root.stUsbConnected ? "#2ECC71" : "#FF9F0A"
                        font.pixelSize: 19
                        font.bold: true
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: i18n.t("internal_count_label") + " : " + root.stInternalCount + "   •   " + i18n.t("free_space_label") + " : " + root.stFreeMb + " MB"
                        color: "white"
                        font.pixelSize: 19
                    }
                }
            }

            ArrowButton {
                text: i18n.t("action_export_usb") + " (" + root.stInternalCount + ")"
                enabled: root.stUsbConnected && root.stInternalCount > 0 && !root.isSessionRunning
                opacity: enabled ? 1.0 : 0.45
                onClicked: root.sendCommand("export_usb")
            }

            ArrowButton {
                text: i18n.t("action_clear_internal")
                enabled: root.stInternalCount > 0 && !root.isSessionRunning
                opacity: enabled ? 1.0 : 0.45
                onClicked: root.askClearInternal()
            }

            // Carrousel Apercu des captures
            Column {
                width: tabStorage.width
                spacing: 8
                visible: cfg.showPreview && (galleryModel.count > 0 || (root.stUsbConnected && root.stUsbCount > 0) || root.stInternalCount > 0)

                Item {
                    width: tabStorage.width
                    height: 50

                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        height: 1; color: "#33FFFFFF"
                    }

                    Text {
                        anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                        text: i18n.t("preview_label")
                        color: cfg.accentColor; font.pixelSize: 22; font.bold: true
                    }

                    // Selecteur USB / Interne + compteur 1 / N
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Text {
                            visible: galleryModel.count > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: (root.galleryIndex + 1) + " / " + galleryModel.count
                            color: "#CCCCCC"; font.pixelSize: 18; font.bold: true
                        }

                        Rectangle {
                            visible: root.stUsbConnected && root.stInternalCount > 0
                            width: 84; height: 34; radius: 7
                            color: root.effectiveGallerySource === "usb" ? cfg.accentColor : "#252932"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text { anchors.centerIn: parent; text: i18n.t("gallery_source_usb"); color: "white"; font.pixelSize: 16; font.bold: root.effectiveGallerySource === "usb" }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.gallerySource = "usb";
                                    root.galleryIndex = 0;
                                }
                            }
                        }

                        Rectangle {
                            visible: root.stUsbConnected && root.stInternalCount > 0
                            width: 96; height: 34; radius: 7
                            color: root.effectiveGallerySource === "internal" ? cfg.accentColor : "#252932"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text { anchors.centerIn: parent; text: i18n.t("gallery_source_internal"); color: "white"; font.pixelSize: 16; font.bold: root.effectiveGallerySource === "internal" }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.gallerySource = "internal";
                                    root.galleryIndex = 0;
                                }
                            }
                        }
                    }
                }

                Text {
                    x: 20
                    width: tabStorage.width - 40
                    visible: galleryModel.count > 0
                    color: "#AAAAAA"
                    font.pixelSize: 17
                    text: i18n.t("long_press_hint")
                }

                // Ligne Carrousel : [ < ]  [ Image ]  [ > ]
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 16

                    // Bouton Precedent <
                    Rectangle {
                        visible: galleryModel.count > 1
                        width: 74
                        height: 264
                        radius: 10
                        color: prevArea.pressed ? cfg.accentColor : "#252932"
                        border.color: prevArea.pressed ? "#FFFFFF" : "#55FFFFFF"
                        border.width: 1.5

                        Text {
                            anchors.centerIn: parent
                            text: "<"
                            color: "white"
                            font.pixelSize: 36
                            font.bold: true
                        }

                        MouseArea {
                            id: prevArea
                            anchors.fill: parent
                            onClicked: root.prevGalleryImage()
                        }
                    }

                    // Cadre Image 800x480 (ratio 5:3) - Appui long pour supprimer
                    Rectangle {
                        width: 440
                        height: 264
                        radius: 10
                        color: "#B80A1424"
                        border.color: imgArea.pressed ? "#FF8A80" : "#5578A5D7"
                        border.width: imgArea.pressed ? 2 : 1.4
                        clip: true

                        Image {
                            id: previewImg
                            anchors.fill: parent
                            anchors.margins: 8
                            source: root.currentGalleryImageUrl()
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            smooth: true
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 32
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignHCenter
                            visible: previewImg.status === Image.Error || (previewImg.status === Image.Null && root.currentGalleryImageUrl() === "")
                            text: i18n.t("preview_unavailable") + "\n" + root.currentGalleryFileName()
                            color: "#B8C7DC"
                            font.pixelSize: 17
                        }

                        // Bandeau nom fichier en bas de l'aperçu
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 28
                            color: "#B8000000"
                            visible: root.currentGalleryFileName() !== ""

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideMiddle
                                text: root.currentGalleryFileName()
                                color: "#E2E8F0"
                                font.pixelSize: 14
                            }
                        }

                        MouseArea {
                            id: imgArea
                            anchors.fill: parent
                            onPressAndHold: root.askDeleteCurrentShot()
                        }
                    }

                    // Bouton Suivant >
                    Rectangle {
                        visible: galleryModel.count > 1
                        width: 74
                        height: 264
                        radius: 10
                        color: nextArea.pressed ? cfg.accentColor : "#252932"
                        border.color: nextArea.pressed ? "#FFFFFF" : "#55FFFFFF"
                        border.width: 1.5

                        Text {
                            anchors.centerIn: parent
                            text: ">"
                            color: "white"
                            font.pixelSize: 36
                            font.bold: true
                        }

                        MouseArea {
                            id: nextArea
                            anchors.fill: parent
                            onClicked: root.nextGalleryImage()
                        }
                    }
                }
            }
        }

        // ================= ONGLET 2 : GENERAL =================
        Column {
            id: tabGeneral
            width: scrollArea.width
            spacing: 6
            visible: root.activeTab === 2

            // Langue
            Item {
                width: tabGeneral.width
                height: Math.max(76, langRow.height + 24)
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: i18n.t("language"); color: "white"; font.pixelSize: 25
                }
                Flow {
                    id: langRow
                    width: 450
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    layoutDirection: Qt.RightToLeft
                    spacing: 8
                    Rectangle {
                        width: 90; height: 44; radius: 8
                        color: cfg.language === "auto" ? cfg.accentColor : "#2A2A2A"
                        border.color: "#66FFFFFF"; border.width: 1
                        Text { anchors.centerIn: parent; text: i18n.t("lang_auto"); color: "white"; font.pixelSize: 19 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                cfg.language = "auto";
                                cfg.save();
                                i18n.loadLanguage("auto");
                            }
                        }
                    }
                    Repeater {
                        model: langModel
                        delegate: Rectangle {
                            width: 68; height: 44; radius: 8
                            color: cfg.language === model.fileBaseName ? cfg.accentColor : "#2A2A2A"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text { anchors.centerIn: parent; text: model.fileBaseName.toUpperCase(); color: "white"; font.pixelSize: 19; font.bold: true }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    cfg.language = model.fileBaseName;
                                    cfg.save();
                                    i18n.loadLanguage(cfg.language);
                                }
                            }
                        }
                    }
                }
            }

            // Seuil securite eMMC (/fs/images)
            Item {
                width: tabGeneral.width; height: 74
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: i18n.t("min_free_label"); color: "white"; font.pixelSize: 24
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Repeater {
                        model: cfg.minFreePresets
                        delegate: Rectangle {
                            width: 98; height: 46; radius: 8
                            color: cfg.minFreeMb === modelData ? cfg.accentColor : "#2A2A2A"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text { anchors.centerIn: parent; text: modelData + " MB"; color: "white"; font.pixelSize: 19; font.bold: cfg.minFreeMb === modelData }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { cfg.minFreeMb = modelData; cfg.save(); }
                            }
                        }
                    }
                }
            }

            // Prefixe fichier
            Item {
                width: tabGeneral.width; height: 74
                Text {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    text: i18n.t("prefix_label"); color: "white"; font.pixelSize: 24
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Repeater {
                        model: cfg.prefixPresets
                        delegate: Rectangle {
                            width: 132; height: 46; radius: 8
                            color: cfg.filePrefix === modelData ? cfg.accentColor : "#2A2A2A"
                            border.color: "#66FFFFFF"; border.width: 1
                            Text { anchors.centerIn: parent; text: modelData; color: "white"; font.pixelSize: 19; font.bold: cfg.filePrefix === modelData }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { cfg.filePrefix = modelData; cfg.save(); }
                            }
                        }
                    }
                }
            }

            SettingsSwitch {
                text: i18n.t("show_preview_label")
                toggled: cfg.showPreview
                onToggleButtonClicked: { cfg.showPreview = !cfg.showPreview; cfg.save(); }
            }
        }

        // ================= ONGLET 3 : A PROPOS & CREDITS =================
        Column {
            id: tabAbout
            width: scrollArea.width
            spacing: 12
            visible: root.activeTab === 3

            Item {
                width: tabAbout.width; height: 54
                Row {
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Text { text: "SYNCSHOT"; color: "#F5F8FF"; font.pixelSize: 24; font.bold: true }
                    Text { text: "v" + cfg.modVersion; color: "#2E9BFF"; font.pixelSize: 24; font.bold: true }
                }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Repeater {
                        model: [
                            { key: "all",     labelKey: "about_all" },
                            { key: "credits", labelKey: "about_credits" }
                        ]
                        delegate: Rectangle {
                            width: 136; height: 38; radius: 8
                            color: root.readmeFilter === modelData.key ? cfg.accentColor : "#252932"
                            border.color: root.readmeFilter === modelData.key ? "#FFFFFF" : "#66FFFFFF"
                            border.width: 1
                            Text { anchors.centerIn: parent; text: i18n.t(modelData.labelKey); color: "white"; font.pixelSize: 18; font.bold: root.readmeFilter === modelData.key }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: { root.readmeFilter = modelData.key; root.updateReadmeHtml(); }
                            }
                        }
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 20

                // Carte 1 : Daemon SyncShot
                Rectangle {
                    width: 340; height: 106; radius: 12
                    color: "#C0122138"
                    border.color: root.daemonActive ? "#2ECC71" : "#6678A5D7"
                    border.width: 1.6

                    Column {
                        anchors.centerIn: parent; spacing: 6
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 22; height: 22; radius: 11
                            color: root.daemonActive ? "#2ECC71" : "#64748B"
                        }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "SyncShot Daemon"; color: "white"; font.pixelSize: 18; font.bold: true }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.daemonActive ? i18n.t("about_daemon_active") : i18n.t("about_daemon_inactive")
                            color: root.daemonActive ? "#2ECC71" : "#9AAEC9"
                            font.pixelSize: 15; font.bold: root.daemonActive
                        }
                    }
                }

                // Carte 2 : Binaire natif QNX
                Rectangle {
                    width: 340; height: 106; radius: 12
                    color: "#C0122138"
                    border.color: "#2E9BFF"
                    border.width: 1.6

                    Column {
                        anchors.centerIn: parent; spacing: 6
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter; width: 38; height: 26
                            Rectangle { anchors.fill: parent; radius: 4; color: "transparent"; border.color: "white"; border.width: 2 }
                            Rectangle { anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: "transparent"; border.color: "#2E9BFF"; border.width: 2 }
                        }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "/fs/mp/usr/bin/screenshot"; color: "white"; font.pixelSize: 17; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: i18n.t("about_binary_ok"); color: "#9AAEC9"; font.pixelSize: 15 }
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: tabAbout.width - 40
                height: readmeBodyText.implicitHeight + 32
                radius: 12
                color: "#B80A1424"
                border.color: "#5578A5D7"
                border.width: 1

                Text {
                    id: readmeBodyText
                    x: 16; y: 16
                    width: parent.width - 32
                    textFormat: Text.StyledText
                    wrapMode: Text.WordWrap
                    color: "#E2E8F0"
                    font.pixelSize: 18
                    text: root.readmeHtml
                }
            }
        }
    }

    // Boite de confirmation (vider memoire interne OU supprimer 1 capture)
    Rectangle {
        anchors.fill: parent
        color: "#B8000000"
        visible: confirmVisible
        z: 999

        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors.centerIn: parent; width: 540; height: 260; radius: 14
            color: "#1B1E24"; border.color: cfg.accentColor; border.width: 2

            Column {
                anchors.centerIn: parent; width: parent.width - 48; spacing: 18
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    color: "white"; font.pixelSize: 27; font.bold: true
                    text: root.confirmAction === "delete_shot"
                          ? i18n.t("confirm_delete_title")
                          : i18n.t("confirm_clear_title")
                }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap; color: "#CCCCCC"; font.pixelSize: 20
                    text: root.confirmAction === "delete_shot"
                          ? (i18n.t("confirm_delete_msg") + "\n" + root.deleteFileName)
                          : i18n.t("confirm_clear_msg")
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 24
                    Rectangle {
                        width: 180; height: 54; radius: 10; color: "#333842"; border.color: "#77FFFFFF"; border.width: 1
                        Text { anchors.centerIn: parent; text: i18n.t("btn_cancel"); color: "white"; font.pixelSize: 22 }
                        MouseArea { anchors.fill: parent; onClicked: root.confirmVisible = false }
                    }
                    Rectangle {
                        width: 180; height: 54; radius: 10; color: "#C62828"; border.color: "#FF8A80"; border.width: 1
                        Text { anchors.centerIn: parent; text: i18n.t("btn_confirm"); color: "white"; font.pixelSize: 22; font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.executeConfirmAction()
                        }
                    }
                }
            }
        }
    }
}