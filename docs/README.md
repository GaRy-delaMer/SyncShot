# SyncShot v1.1

Native **800×480** lossless BMP screenshot utility for jailbroken **Ford SYNC 3.4** with **Custom Settings v1.1**.

## Features
- **Zero-conflict architecture:** Does not patch any stock SYNC 3 QML file (`Home`, `StatusBar`, `Nav`, etc.).
- **Native full-screen capture:** Uses `/fs/mp/usr/bin/screenshot` to capture everything on screen (Navigation map, CalmScreen videos, CarPlay/UI overlays).
- **Single & Burst modes:** Configurable timer delay (`3s` to `30s`), burst interval (`5s` to `30s`), shot count (`3`, `5`, `10`, `20` or `∞`), and instant cancel.
- **Smart storage:** Saves to USB (`/SyncShot/`) by default, with optional internal fallback in `/fs/images/fmods_mods_data/syncshot/captures/` and configurable free-space safety margin.
- **USB Trigger (optional):** Place an empty `syncshot.trigger` file on your USB drive to take a capture automatically when plugged in.
- **Multilingual UI:** `Auto`, `EN`, `FR`, `DE` (extensible via JSON files in `/fs/images/fmods_mods_data/syncshot/lang/`).

## Requirements
- Jailbroken Ford SYNC 3.4 with **FMods Tools**
- **Custom Settings v1.1** installed

## Installation & Uninstall
- Extract the archive to the root of a FAT32/exFAT USB drive (`SyncMyMod/` and `DONTINDX.MSA`).
- Plug the USB drive into SYNC 3 and wait for the completion screen, then unplug to reboot.
- Open **Settings -> Custom Settings -> SyncShot**.
- To **uninstall**, plug the same USB drive back in (6-second countdown; unplug USB to cancel). Saved internal captures are preserved.

## Credits
- **Author:** GaRy delaMer (with the help of AI)
- **FMods Team / Au{R}oN** — SYNC 3 Jailbreak, FMods Tools, `instutility`, and `/fs/images/fmods_mods_data` guidelines.
- **Custom Settings v1.1** — Modular settings integration framework for SYNC 3.
- **Ford SYNC 3 Community** — Feedback, testing, and translations.
![Aperçu de SyncShot](../dist/ScreenShots.png)