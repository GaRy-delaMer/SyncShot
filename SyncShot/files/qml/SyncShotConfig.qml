import QtQuick 2.0

Item {
    id: cfg
    visible: false

    property string modVersion: "1.0"

    property string dataRoot: "file:///fs/images/fmods_mods_data/syncshot/"
    property string configPath: dataRoot + "config.json"
    property string cmdPath: dataRoot + "cmd.txt"
    property string statusPath: dataRoot + "status.json"
    property string capturesPath: dataRoot + "captures/"
    property string langPath: dataRoot + "lang/"
    property string docsPath: dataRoot + "docs/"

    readonly property color accentColor: "#2E9BFF"

    readonly property var delayPresets: [3, 5, 10, 15, 30]
    readonly property var intervalPresets: [5, 10, 15, 30]
    // 0 = continu (jusqu'a arret manuel)
    readonly property var burstPresets: [3, 5, 10, 20, 0]
    readonly property var minFreePresets: [100, 150, 250]
    readonly property var prefixPresets: ["SyncShot", "SYNC3"]

    // ---- Preferences persistees ----
    property string language: "auto"
    // 0 = Simple (retardateur), 1 = Serie (rafale)
    property int captureMode: 0
    property int initialDelay: 5
    property int burstInterval: 10
    property int burstCount: 5
    // 0 = USB prioritaire (repli interne), 1 = USB uniquement, 2 = Interne uniquement
    property int destPolicy: 0
    property bool usbTrigger: false
    property int minFreeMb: 150
    property string filePrefix: "SyncShot"
    property bool showPreview: true

    signal configLoaded()

    function resetDefaults() {
        language = "auto";
        captureMode = 0;
        initialDelay = 5;
        burstInterval = 10;
        burstCount = 5;
        destPolicy = 0;
        usbTrigger = false;
        minFreeMb = 150;
        filePrefix = "SyncShot";
        showPreview = true;
    }

    function applyObject(obj) {
        if (!obj) return;
        if (typeof obj.language === "string")       language = obj.language;
        if (typeof obj.captureMode === "number")    captureMode = obj.captureMode;
        if (typeof obj.initialDelay === "number")   initialDelay = obj.initialDelay;
        if (typeof obj.burstInterval === "number")  burstInterval = obj.burstInterval;
        if (typeof obj.burstCount === "number")     burstCount = obj.burstCount;
        if (typeof obj.destPolicy === "number")     destPolicy = obj.destPolicy;
        if (typeof obj.usbTrigger === "boolean")    usbTrigger = obj.usbTrigger;
        if (typeof obj.minFreeMb === "number")      minFreeMb = obj.minFreeMb;
        if (typeof obj.filePrefix === "string" && obj.filePrefix !== "") filePrefix = obj.filePrefix;
        if (typeof obj.showPreview === "boolean")   showPreview = obj.showPreview;
    }

    function toJsonString() {
        return JSON.stringify({
            language: language,
            captureMode: captureMode,
            initialDelay: initialDelay,
            burstInterval: burstInterval,
            burstCount: burstCount,
            destPolicy: destPolicy,
            usbTrigger: usbTrigger,
            minFreeMb: minFreeMb,
            filePrefix: filePrefix,
            showPreview: showPreview
        });
    }

    function load() {
        try {
            var xhr = new XMLHttpRequest();
            xhr.onreadystatechange = function() {
                if (xhr.readyState === XMLHttpRequest.DONE) {
                    if (xhr.status === 200 || xhr.status === 0) {
                        var raw = (xhr.responseText || "").trim();
                        if (raw.length > 0) {
                            try {
                                cfg.applyObject(JSON.parse(raw));
                            } catch (e) {}
                        }
                    }
                    cfg.configLoaded();
                }
            };
            xhr.open("GET", cfg.configPath);
            xhr.send();
        } catch (e) {
            cfg.configLoaded();
        }
    }

    function save() {
        try {
            var xhr = new XMLHttpRequest();
            xhr.open("PUT", cfg.configPath);
            xhr.send(cfg.toJsonString());
        } catch (e) {}
    }
}
