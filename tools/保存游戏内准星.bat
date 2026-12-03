@echo off
chcp 65001 >nul
setlocal
set "MOD_DIR=%~dp0"
echo ============================================================
echo   Arrow Arc Pro - 保存游戏内准星设置 (Save In-Game Crosshair)
echo ============================================================
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference = 'Stop'; " ^
  "$modDir = $env:MOD_DIR.TrimEnd('\'); " ^
  "$cand = @((Join-Path $modDir '..\..\kcd.log'), (Join-Path $modDir '..\kcd.log')); " ^
  "$logPath = $cand | Where-Object { [System.IO.File]::Exists($_) } | Select-Object -First 1; " ^
  "if (-not $logPath) { Write-Host '[错误] 未找到 kcd.log，请确保本脚本位于 KingdomComeDeliverance2\Mods\arrow_arc\ 目录内！' -ForegroundColor Red; exit 1 }; " ^
  "$marker = '[arrow_arc] SAVE_CONFIG '; " ^
  "$fs = New-Object System.IO.FileStream($logPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite); " ^
  "$sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8); " ^
  "$last = $null; while ($null -ne ($ln = $sr.ReadLine())) { if ($ln.Contains($marker)) { $last = $ln } }; " ^
  "$sr.Dispose(); $fs.Dispose(); " ^
  "if (-not $last) { Write-Host '[提示] kcd.log 中暂无保存记录。请先在游戏中按 ESC -> 准星设置 -> 调整并点击「保存配置」。' -ForegroundColor Yellow; exit 1 }; " ^
  "$idx = $last.IndexOf($marker); " ^
  "$j = $last.Substring($idx + $marker.Length).Trim() | ConvertFrom-Json; " ^
  "$x = $j.crosshair; " ^
  "$b = { param($v) if ($v) { '1' } else { '0' } }; " ^
  "$rev = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(); " ^
  "$inv = [System.Globalization.CultureInfo]::InvariantCulture; " ^
  "$out = @(" ^
  "  'rev=' + $rev," ^
  "  'trajectory=' + (& $b $j.trajectory)," ^
  "  'impactMark=' + (& $b $j.impactMark)," ^
  "  'distanceLabel=' + (& $b $j.distanceLabel)," ^
  "  'noSway=' + (& $b $j.noSway)," ^
  "  'targetHighlight=' + (& $b $j.targetHighlight)," ^
  "  'previewWhileDrawing=' + (& $b $j.previewWhileDrawing)," ^
  "  'boldLines=' + (& $b $j.boldLines)," ^
  "  'lineStyle=' + $j.lineStyle," ^
  "  'markScale=' + ([string]::Format($inv, '{0:F2}', [double]$j.markScale))," ^
  "  'lineColorHex=' + $j.lineColorHex," ^
  "  'markColorHex=' + $j.markColorHex," ^
  "  'targetColorHex=' + $j.targetColorHex," ^
  "  'outlineShow=' + (& $b $x.outlineShow)," ^
  "  'outlineAlpha=' + ([string]::Format($inv, '{0:F2}', [double]$x.outlineAlpha))," ^
  "  'dotShow=' + (& $b $x.dotShow)," ^
  "  'dotSize=' + ([string]::Format($inv, '{0:F2}', [double]$x.dotSize))," ^
  "  'dotAlpha=' + ([string]::Format($inv, '{0:F2}', [double]$x.dotAlpha))," ^
  "  'innerShow=' + (& $b $x.innerShow)," ^
  "  'innerLength=' + ([string]::Format($inv, '{0:F2}', [double]$x.innerLength))," ^
  "  'innerThickness=' + [int]$x.innerThickness," ^
  "  'innerOffset=' + ([string]::Format($inv, '{0:F2}', [double]$x.innerOffset))," ^
  "  'innerAlpha=' + ([string]::Format($inv, '{0:F2}', [double]$x.innerAlpha))," ^
  "  'outerShow=' + (& $b $x.outerShow)," ^
  "  'outerLength=' + ([string]::Format($inv, '{0:F2}', [double]$x.outerLength))," ^
  "  'outerThickness=' + [int]$x.outerThickness," ^
  "  'outerOffset=' + ([string]::Format($inv, '{0:F2}', [double]$x.outerOffset))," ^
  "  'outerAlpha=' + ([string]::Format($inv, '{0:F2}', [double]$x.outerAlpha))" ^
  "); " ^
  "$dstDir = Join-Path $modDir 'Data\scripts\arrow_arc'; " ^
  "[System.IO.Directory]::CreateDirectory($dstDir) | Out-Null; " ^
  "$dst = Join-Path $dstDir 'live_cfg.txt'; " ^
  "[System.IO.File]::WriteAllText($dst, ($out -join \"`n\") + \"`n\", (New-Object System.Text.UTF8Encoding($false))); " ^
  "Write-Host ('[成功] 你的游戏内准星配置已永久保存！下次启动游戏自动生效。') -ForegroundColor Green; " ^
  "Write-Host ('       颜色: ' + $j.markColorHex + ' | 抛物线: ' + $j.lineStyle + ' | 内线: 长=' + $x.innerLength + 'px 粗=' + $x.innerThickness + 'px 偏移=' + $x.innerOffset + 'px'); " ^
  "Write-Host ('       写入文件: ' + $dst)"

echo.
pause
