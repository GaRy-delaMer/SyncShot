$ErrorActionPreference = "Stop"

# BUILD Mod - SyncShot (via mod.json)

$Base       = $PSScriptRoot
$ConfigPath = Join-Path $Base "mod.json"
$Stage      = Join-Path $Base "staging"
$OutDir     = Join-Path $Base "dist"
$Utf8NoBom  = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path $ConfigPath)) { throw "Fichier mod.json introuvable : $ConfigPath" }
$Cfg = Get-Content -Path $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json

$ModVersion = $Cfg.version
$ModName    = $Cfg.modName
$FancyName  = $Cfg.fancyName
$IconBase   = if ([string]::IsNullOrWhiteSpace($Cfg.iconBaseName)) { "syncshot_icon" } else { $Cfg.iconBaseName }
$ZipName    = $Cfg.zipName.Replace("{version}", $ModVersion).Replace("{fancyName}", $FancyName)

function Copy-AsUnixText($Source, $Dest, [hashtable]$Replacements = $null) {
    if (-not (Test-Path $Source)) { throw "Fichier manquant : $Source" }
    $dir = Split-Path $Dest -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $content = [System.IO.File]::ReadAllText($Source, [System.Text.Encoding]::UTF8)
    $content = $content -replace "`r`n", "`n" -replace "`r", "`n"
    if ($Replacements) {
        foreach ($pattern in $Replacements.Keys) {
            $content = [regex]::Replace($content, $pattern, $Replacements[$pattern], [System.Text.RegularExpressions.RegexOptions]::Multiline)
        }
    }
    [System.IO.File]::WriteAllText($Dest, $content, $Utf8NoBom)
}

function Copy-OptionalFile($Candidates, $Dest, [switch]$AsText) {
    foreach ($c in $Candidates) {
        if (Test-Path $c) {
            if ($AsText) { Copy-AsUnixText $c $Dest }
            else {
                $dir = Split-Path $Dest -Parent
                if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
                Copy-Item $c $Dest -Force
            }
            return
        }
    }
    Write-Warning "Fichier optionnel non trouve : $($Candidates[0])"
}

# Regénère toujours les images et icônes depuis mod.json avant le packaging
$BuildImages = Join-Path $Base "build_images.ps1"
$BuildIcons  = Join-Path $Base "build_icons.ps1"

if (Test-Path $BuildImages) {
    Write-Host "Generation des images d'installation (v$ModVersion)..." -ForegroundColor Cyan
    & $BuildImages
}
if (Test-Path $BuildIcons) {
    Write-Host "Generation des icones..." -ForegroundColor Cyan
    & $BuildIcons
}

if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force }
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }

$ModRoot   = Join-Path $Stage "SyncShot"
$SyncMyMod = Join-Path $ModRoot "SyncMyMod"
New-Item -ItemType Directory -Path $SyncMyMod -Force | Out-Null
New-Item -ItemType File -Path "$ModRoot\DONTINDX.MSA" -Force | Out-Null

# 1. autoinstall.sh (version/nom synchronises depuis mod.json)
Copy-AsUnixText "$Base\installeurs\autoinstall.sh" "$SyncMyMod\autoinstall.sh" @{
    '^MODNAME="[^"]*"'   = "MODNAME=""$ModName"""
    '^FANCYNAME="[^"]*"' = "FANCYNAME=""$FancyName"""
    '^VERSION="[^"]*"'   = "VERSION=""$ModVersion"""
}

# 2. QML (modVersion synchronise depuis mod.json)
Copy-AsUnixText "$Base\SyncShot\files\qml\SyncShotConfig.qml" "$SyncMyMod\files\qml\SyncShotConfig.qml" @{
    'property string modVersion: "[^"]*"' = "property string modVersion: ""$ModVersion"""
}
Copy-AsUnixText "$Base\SyncShot\files\qml\SyncShotI18n.qml" "$SyncMyMod\files\qml\SyncShotI18n.qml"
Copy-AsUnixText "$Base\SyncShot\files\qml\SyncShotSettings.qml" "$SyncMyMod\files\qml\SyncShotSettings.qml"

# 3. Daemon shell QNX
Copy-AsUnixText "$Base\SyncShot\files\scripts\syncshot_daemon.sh" "$SyncMyMod\files\scripts\syncshot_daemon.sh"

# 4. Langues JSON
$LangFiles = Get-ChildItem "$Base\SyncShot\files\langs\*.json" -ErrorAction SilentlyContinue
if (-not $LangFiles -or $LangFiles.Count -eq 0) {
    throw "Aucun fichier JSON trouve dans $Base\SyncShot\files\langs\"
}
foreach ($j in $LangFiles) {
    Copy-AsUnixText $j.FullName "$SyncMyMod\files\lang\$($j.Name)"
}

# 5. Images d'installation 800x480 & Icones Custom Settings
foreach ($img in @("installation_completed.png", "installation_aborted.png", "installation_uninstalled.png")) {
    Copy-OptionalFile @("$Base\assets\$img", "$Base\$img") "$SyncMyMod\$img"
}
foreach ($ic in @("${IconBase}.png", "${IconBase}_day.png")) {
    Copy-OptionalFile @("$Base\assets\$ic") "$SyncMyMod\files\icons\$ic"
}

# 6. Docs README (racine du ZIP + embarques pour l'onglet A propos)
foreach ($rm in @("README.md", "README_FR.md", "README_DE.md")) {
    Copy-OptionalFile @("$Base\docs\$rm", "$Base\$rm") "$ModRoot\$rm" -AsText
    Copy-OptionalFile @("$Base\docs\$rm", "$Base\$rm") "$SyncMyMod\files\docs\$rm" -AsText
}

# 7. Archive finale
$ZipDest = Join-Path $OutDir $ZipName
Compress-Archive -Path "$ModRoot\*" -DestinationPath $ZipDest -Force

if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force }

Write-Host "Archive prete : $ZipDest" -ForegroundColor Green
