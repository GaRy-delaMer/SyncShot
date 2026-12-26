Add-Type -AssemblyName System.Drawing

# BUILD Icones - SyncShot (via mod.json)

$Base       = $PSScriptRoot
$ConfigPath = Join-Path $Base "mod.json"
$AssetsDir  = Join-Path $Base "assets"

if (-not (Test-Path $ConfigPath)) { throw "Fichier mod.json introuvable : $ConfigPath" }
if (-not (Test-Path $AssetsDir))  { New-Item -ItemType Directory -Path $AssetsDir -Force | Out-Null }

$Cfg = Get-Content -Path $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
$IconBase = if ([string]::IsNullOrWhiteSpace($Cfg.iconBaseName)) { "syncshot_icon" } else { $Cfg.iconBaseName }

function New-RoundedRectPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Draw-SyncShotSettingsIcon([string]$OutPath, [System.Drawing.Color]$StrokeColor) {
    $bmp = New-Object System.Drawing.Bitmap(84, 84, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

    $pen = New-Object System.Drawing.Pen($StrokeColor, 3.4)
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $brush = New-Object System.Drawing.SolidBrush($StrokeColor)

    # Boitier appareil photo minimaliste (proche du style MY20)
    $bodyPath = New-RoundedRectPath 11 23 62 44 9
    $g.DrawPath($pen, $bodyPath)
    $bodyPath.Dispose()

    # Viseur superieur integre
    $vfPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $vfPath.AddLine(28, 23, 33, 14)
    $vfPath.AddLine(33, 14, 51, 14)
    $vfPath.AddLine(51, 14, 56, 23)
    $g.DrawPath($pen, $vfPath)
    $vfPath.Dispose()

    # Objectif central + point d'obturateur
    $g.DrawEllipse($pen, 28, 31, 28, 28)
    $g.FillEllipse($brush, 38, 41, 8, 8)

    # Petit temoin flash en haut a droite du boitier
    $g.FillEllipse($brush, 60, 30, 5, 5)

    $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)

    $brush.Dispose()
    $pen.Dispose()
    $g.Dispose()
    $bmp.Dispose()
}

$NightPath = Join-Path $AssetsDir "$IconBase.png"
$DayPath   = Join-Path $AssetsDir "${IconBase}_day.png"

Draw-SyncShotSettingsIcon $NightPath ([System.Drawing.Color]::White)
Draw-SyncShotSettingsIcon $DayPath   ([System.Drawing.Color]::FromArgb(255, 43, 62, 80))

Write-Host "Icones Custom Settings creees :" -ForegroundColor Green
Write-Host " - $NightPath" -ForegroundColor Gray
Write-Host " - $DayPath" -ForegroundColor Gray
