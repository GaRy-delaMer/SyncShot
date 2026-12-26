# SyncShot v1.1

Natives **800×480** BMP-Screenshot-Tool für gejailbreaktes **Ford SYNC 3.4** mit **Custom Settings v1.1**.

## Funktionen
- **Konfliktfreie Architektur:** Verändert keine originalen SYNC 3 QML-Systemdateien (`Home`, `StatusBar`, `Nav` usw.).
- **Vollständige Bildschirmaufnahme:** Nutzt `/fs/mp/usr/bin/screenshot` für den gesamten Bildschirminhalt (Live-Navigation, CalmScreen-Videos, Overlays).
- **Einzel- & Serienmodus:** Einstellbare Verzögerung (`3s` bis `30s`), Serienintervall (`5s` bis `30s`), Bildanzahl (`3`, `5`, `10`, `20` oder `∞`) und Sofortabbruch.
- **Intelligenter Speicher:** Speichert bevorzugt auf USB (`/SyncShot/`), optional mit internem Fallback in `/fs/images/fmods_mods_data/syncshot/captures/` und Sicherheitsreserve.
- **USB-Auslöser (optional):** Eine Datei `syncshot.trigger` auf dem USB-Stick löst beim Einstecken automatisch eine Aufnahme aus.
- **Mehrsprachig:** `Auto`, `EN`, `FR`, `DE` (erweiterbar per JSON in `/fs/images/fmods_mods_data/syncshot/lang/`).

## Voraussetzungen
- Gejailbreaktes Ford SYNC 3.4 mit **FMods Tools**
- Installiertes **Custom Settings v1.1**

## Installation & Deinstallation
- Archiv in das Stammverzeichnis eines FAT32/exFAT-USB-Sticks entpacken (`SyncMyMod/` und `DONTINDX.MSA`).
- USB-Stick im Fahrzeug einstecken, Abschlussbildschirm abwarten und Stick zum Neustart abziehen.
- **Einstellungen -> Custom Settings -> SyncShot** öffnen.
- Zum **Deinstallieren** denselben USB-Stick erneut einstecken (6 Sekunden Countdown, zum Abbrechen Stick abziehen). Interne Aufnahmen bleiben erhalten.

## Danksagung
- **Autor:** GaRy delaMer (mit Unterstützung von KI)
- **FMods Team / Au{R}oN** — SYNC 3 Jailbreak, FMods Tools, `instutility` und `/fs/images/fmods_mods_data`-Empfehlungen.
- **Custom Settings v1.1** — Modulares Einstellungs-Framework für SYNC 3.
- **Ford SYNC 3 Community** — Tests, Feedback und Übersetzungen.