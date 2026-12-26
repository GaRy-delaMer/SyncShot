Add-Type -AssemblyName System.Drawing

# BUILD Images - Generique via mod.json

$Base       = $PSScriptRoot
$ConfigPath = Join-Path $Base "mod.json"
$OutDir     = Join-Path $Base "assets"

if (-not (Test-Path $ConfigPath)) { throw "Fichier mod.json introuvable : $ConfigPath" }
if (-not (Test-Path $OutDir))     { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }

$Cfg = Get-Content -Path $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json

function Resolve-Tokens([string]$Text) {
    if ([string]::IsNullOrEmpty($Text)) { return "" }
    $t = $Text.Replace("{version}", $Cfg.version)
    $t = $t.Replace("{fancyName}", $Cfg.fancyName)
    $t = $t.Replace("{displayName}", $Cfg.displayName)
    return $t
}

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

function Draw-CardIcon([System.Drawing.Graphics]$g, [string]$IconType, [float]$ix, [float]$iy, [System.Drawing.Pen]$pWhite, [System.Drawing.Pen]$pBlue, [System.Drawing.Brush]$bBlue) {
    switch ($IconType) {
        "camera" {
            $camBody = New-RoundedRectPath ($ix - 26) ($iy - 16) 52 34 7
            $g.DrawPath($pWhite, $camBody); $camBody.Dispose()
            $g.DrawEllipse($pBlue, ($ix - 10), ($iy - 9), 20, 20)
            $g.FillEllipse($bBlue, ($ix - 4), ($iy - 3), 8, 8)
            $g.DrawLine($pWhite, ($ix - 10), ($iy - 16), ($ix - 6), ($iy - 22))
            $g.DrawLine($pWhite, ($ix - 6), ($iy - 22), ($ix + 6), ($iy - 22))
            $g.DrawLine($pWhite, ($ix + 6), ($iy - 22), ($ix + 10), ($iy - 16))
        }
        "timer" {
            $g.DrawEllipse($pWhite, ($ix - 20), ($iy - 18), 40, 40)
            $g.DrawLine($pWhite, ($ix - 6), ($iy - 24), ($ix + 6), ($iy - 24))
            $g.DrawLine($pWhite, $ix, ($iy - 24), $ix, ($iy - 18))
            $g.DrawLine($pBlue, $ix, ($iy + 2), $ix, ($iy - 10))
            $g.DrawLine($pWhite, $ix, ($iy + 2), ($ix + 9), ($iy + 8))
            $g.FillEllipse($bBlue, ($ix - 3), ($iy - 1), 6, 6)
        }
        "usb" {
            $usbBody = New-RoundedRectPath ($ix - 18) ($iy - 14) 36 32 6
            $g.DrawPath($pWhite, $usbBody); $usbBody.Dispose()
            $usbHead = New-RoundedRectPath ($ix - 11) ($iy - 24) 22 10 2
            $g.DrawPath($pBlue, $usbHead); $usbHead.Dispose()
            $g.FillEllipse($bBlue, ($ix - 4), ($iy - 2), 8, 8)
        }
        default {
            $g.DrawEllipse($pWhite, ($ix - 20), ($iy - 20), 40, 40)
            $g.FillEllipse($bBlue, ($ix - 6), ($iy - 6), 12, 12)
        }
    }
}

function Draw-InstallImage {
    param(
        [string]$OutputPath,
        [string]$Mode
    )

    $W = 800; $H = 480
    $bmp = New-Object System.Drawing.Bitmap($W, $H)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

    $bgTop    = [System.Drawing.Color]::FromArgb(255, 7, 15, 28)
    $bgBottom = [System.Drawing.Color]::FromArgb(255, 14, 28, 50)
    $cardFill = [System.Drawing.Color]::FromArgb(190, 18, 33, 56)
    $cardEdge = [System.Drawing.Color]::FromArgb(110, 120, 165, 215)
    $msgFill  = [System.Drawing.Color]::FromArgb(220, 10, 20, 36)
    $white    = [System.Drawing.Color]::FromArgb(255, 245, 248, 255)
    $muted    = [System.Drawing.Color]::FromArgb(255, 175, 192, 215)
    $fordBlue = [System.Drawing.Color]::FromArgb(255, 46, 155, 255)

    if ($Mode -eq "completed") {
        $accent    = [System.Drawing.Color]::FromArgb(255, 46, 204, 113)
        $badgeBg   = [System.Drawing.Color]::FromArgb(70, 46, 204, 113)
        $modeCfg   = $Cfg.images.completed
    } elseif ($Mode -eq "uninstalled") {
        $accent    = [System.Drawing.Color]::FromArgb(255, 243, 156, 18)
        $badgeBg   = [System.Drawing.Color]::FromArgb(70, 243, 156, 18)
        $modeCfg   = $Cfg.images.uninstalled
    } else {
        $accent    = [System.Drawing.Color]::FromArgb(255, 231, 76, 60)
        $badgeBg   = [System.Drawing.Color]::FromArgb(70, 231, 76, 60)
        $modeCfg   = $Cfg.images.aborted
    }

    $statusTxt = Resolve-Tokens $modeCfg.badge
    $boxTitle  = Resolve-Tokens $modeCfg.title
    $boxBody   = Resolve-Tokens $modeCfg.body
    $footerTxt = Resolve-Tokens $Cfg.images.footer

    $bgRect  = New-Object System.Drawing.Rectangle(0, 0, $W, $H)
    $bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($bgRect, $bgTop, $bgBottom, [float]135)
    $g.FillRectangle($bgBrush, $bgRect)
    $bgBrush.Dispose()

    $accentBrush = New-Object System.Drawing.SolidBrush($accent)
    $g.FillRectangle($accentBrush, 0, 0, $W, 5)

    $fTitle  = New-Object System.Drawing.Font("Segoe UI", 22, [System.Drawing.FontStyle]::Bold)
    $fBadge  = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
    $fCardT  = New-Object System.Drawing.Font("Segoe UI", 13, [System.Drawing.FontStyle]::Bold)
    $fCardS  = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Regular)
    $fBoxT   = New-Object System.Drawing.Font("Segoe UI", 17, [System.Drawing.FontStyle]::Bold)
    $fBoxB   = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Regular)
    $fFooter = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)

    $bWhite = New-Object System.Drawing.SolidBrush($white)
    $bMuted = New-Object System.Drawing.SolidBrush($muted)
    $bBlue  = New-Object System.Drawing.SolidBrush($fordBlue)
    $bCard  = New-Object System.Drawing.SolidBrush($cardFill)
    $pEdge  = New-Object System.Drawing.Pen($cardEdge, 1.4)
    $pWhite = New-Object System.Drawing.Pen($white, 2.2)
    $pBlue  = New-Object System.Drawing.Pen($fordBlue, 2.2)
    $pAcc   = New-Object System.Drawing.Pen($accent, 2.6)

    $dispName = Resolve-Tokens $Cfg.displayName
    $verTxt   = "v$($Cfg.version)"
    $g.DrawString($dispName, $fTitle, $bWhite, 40, 22)
    $titleWidth = $g.MeasureString($dispName, $fTitle).Width
    $g.DrawString($verTxt, $fTitle, $bBlue, (40 + $titleWidth + 4), 22)

    # Badge statut
    $pillPath = New-RoundedRectPath 470 23 290 38 19
    $bPill = New-Object System.Drawing.SolidBrush($badgeBg)
    $pPill = New-Object System.Drawing.Pen($accent, 1.6)
    $g.FillPath($bPill, $pillPath)
    $g.DrawPath($pPill, $pillPath)
    $bPill.Dispose(); $pPill.Dispose(); $pillPath.Dispose()

    if ($Mode -eq "completed") {
        $g.DrawLine($pAcc, 492, 42, 498, 48)
        $g.DrawLine($pAcc, 498, 48, 509, 35)
    } elseif ($Mode -eq "uninstalled") {
        $g.DrawEllipse($pAcc, 490, 32, 20, 20)
        $g.DrawLine($pAcc, 495, 42, 505, 42)
    } else {
        $g.DrawLine($pAcc, 493, 35, 507, 49)
        $g.DrawLine($pAcc, 507, 35, 493, 49)
    }
    $g.DrawString($statusTxt, $fBadge, $bWhite, 520, 32)

    $pDiv = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(70, 255, 255, 255), 1)
    $g.DrawLine($pDiv, 40, 76, 760, 76)
    $pDiv.Dispose()

    $sfCenter = New-Object System.Drawing.StringFormat
    $sfCenter.Alignment = [System.Drawing.StringAlignment]::Center

    # 3 cartes des fonctionnalites lues depuis mod.json
    $xs = @(40, 288, 536)
    $cards = $Cfg.images.cards
    for ($i = 0; $i -lt 3; $i++) {
        $cp = New-RoundedRectPath $xs[$i] 100 224 138 14
        $g.FillPath($bCard, $cp)
        $g.DrawPath($pEdge, $cp)
        $cp.Dispose()

        if ($i -lt $cards.Count) {
            $card = $cards[$i]
            $ix = $xs[$i] + 112
            $iy = 136
            Draw-CardIcon $g $card.icon $ix $iy $pWhite $pBlue $bBlue
            $g.DrawString((Resolve-Tokens $card.title),    $fCardT, $bWhite, [System.Drawing.RectangleF]::new($xs[$i], 178, 224, 26), $sfCenter)
            $g.DrawString((Resolve-Tokens $card.subtitle), $fCardS, $bMuted, [System.Drawing.RectangleF]::new($xs[$i], 204, 224, 20), $sfCenter)
        }
    }

    # Encadre de resume final
    $msgPath = New-RoundedRectPath 40 264 720 144 14
    $bMsg = New-Object System.Drawing.SolidBrush($msgFill)
    $pMsg = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(160, $accent.R, $accent.G, $accent.B), 1.8)
    $g.FillPath($bMsg, $msgPath)
    $g.DrawPath($pMsg, $msgPath)
    $bMsg.Dispose(); $pMsg.Dispose(); $msgPath.Dispose()

    $g.DrawString($boxTitle, $fBoxT, $accentBrush, [System.Drawing.RectangleF]::new(70, 290, 660, 36), $sfCenter)
    $g.DrawString($boxBody,  $fBoxB, $bMuted,      [System.Drawing.RectangleF]::new(76, 336, 648, 56), $sfCenter)

    $g.DrawString($footerTxt, $fFooter, $bWhite, [System.Drawing.RectangleF]::new(40, 428, 720, 28), $sfCenter)

    $bmp.Save($OutputPath, [System.Drawing.Imaging.ImageFormat]::Png)

    $sfCenter.Dispose()
    $fTitle.Dispose(); $fBadge.Dispose(); $fCardT.Dispose(); $fCardS.Dispose(); $fBoxT.Dispose(); $fBoxB.Dispose(); $fFooter.Dispose()
    $bWhite.Dispose(); $bMuted.Dispose(); $bBlue.Dispose(); $bCard.Dispose(); $accentBrush.Dispose()
    $pEdge.Dispose(); $pWhite.Dispose(); $pBlue.Dispose(); $pAcc.Dispose()
    $g.Dispose(); $bmp.Dispose()

    Write-Host "Image creee : $OutputPath" -ForegroundColor Green
}

Draw-InstallImage -OutputPath (Join-Path $OutDir "installation_completed.png")   -Mode "completed"
Draw-InstallImage -OutputPath (Join-Path $OutDir "installation_aborted.png")     -Mode "aborted"
Draw-InstallImage -OutputPath (Join-Path $OutDir "installation_uninstalled.png") -Mode "uninstalled"
