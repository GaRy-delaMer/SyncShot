# SyncShot v1.1

Utilitaire communautaire de capture d’écran native **800×480** (BMP sans perte) pour **Ford SYNC 3.4** jailbreaké avec **Custom Settings v1.1**.

## Fonctionnalités
- **Architecture zéro conflit :** Ne modifie aucun fichier QML système d’origine (`Home`, `StatusBar`, `Nav`, etc.).
- **Capture native complète :** Utilise `/fs/mp/usr/bin/screenshot` pour capturer tout l’écran (carte GPS live, vidéos CalmScreen, surcouches QML).
- **Modes Simple & Série :** Retardateur réglable (`3s` à `30s`), rafale à intervalle (`5s` à `30s`), quantité (`3`, `5`, `10`, `20` ou `∞`) et annulation instantanée.
- **Stockage intelligent :** Enregistre sur clé USB (`/SyncShot/`) en priorité, avec repli optionnel vers `/fs/images/fmods_mods_data/syncshot/captures/` et marge de sécurité configurable.
- **Déclencheur USB (optionnel) :** Déposez un fichier `syncshot.trigger` sur la clé USB pour déclencher une capture automatiquement au branchement.
- **Interface multilingue :** `Auto`, `FR`, `EN`, `DE` (extensible via JSON dans `/fs/images/fmods_mods_data/syncshot/lang/`).

## Prérequis
- Ford SYNC 3.4 jailbreaké avec **FMods Tools**
- **Custom Settings v1.1** installé

## Installation & Désinstallation
- Extrayez l’archive à la racine d’une clé USB FAT32/exFAT (`SyncMyMod/` et `DONTINDX.MSA`).
- Branchez la clé dans le véhicule, attendez l’écran de confirmation, puis retirez la clé pour redémarrer.
- Ouvrez **Réglages -> Custom Settings -> SyncShot**.
- Pour **désinstaller**, rebranchez la même clé USB (compte à rebours de 6s, retirez la clé pour annuler). Vos captures internes sont conservées.

## Crédits
- **Auteur :** GaRy delaMer (avec l’aide de l’IA)
- **FMods Team / Au{R}oN** — Jailbreak SYNC 3, FMods Tools, `instutility` et recommandations de stockage `/fs/images/fmods_mods_data`.
- **Custom Settings v1.1** — Intégration modulaire dans les paramètres SYNC 3.
- **Communauté Ford SYNC 3** — Retours, tests et traductions.