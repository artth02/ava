<#
  Builds the Windows app icon (windows/runner/resources/app_icon.ico) from the
  A.V.A logo PNG. That single .ico is the exe icon, the taskbar icon and the
  window's title-bar icon (Runner.rc -> IDI_APP_ICON -> win32_window.cpp).

  Usage (from the repo root):
    powershell -ExecutionPolicy Bypass -File tool/make_windows_icon.ps1

  The logo is scaled to fit a transparent square with a small margin, once per
  size, and stored as PNG frames (Vista+). Rerun after changing the logo.
#>
param(
  [string]$Source = 'assets/branding/ava_logo.png',
  [string]$Out = 'windows/runner/resources/app_icon.ico',
  [double]$Margin = 0.06
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

# 16/24/32/48 are the shell sizes; 20/40/64 cover 125-200% DPI title bars;
# 256 is the large-icon frame.
$sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256

$srcPath = (Resolve-Path $Source).Path
$src = [System.Drawing.Image]::FromFile($srcPath)
try {
  $frames = foreach ($size in $sizes) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.SmoothingMode = 'HighQuality'
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.PixelOffsetMode = 'HighQuality'
    $g.CompositingQuality = 'HighQuality'

    $scale = ($size * (1 - 2 * $Margin)) / [Math]::Max($src.Width, $src.Height)
    $w = $src.Width * $scale
    $h = $src.Height * $scale
    $g.DrawImage($src, [single](($size - $w) / 2), [single](($size - $h) / 2), [single]$w, [single]$h)
    $g.Dispose()

    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    [pscustomobject]@{ Size = $size; Data = $ms.ToArray() }
  }
}
finally {
  $src.Dispose()
}

# ICONDIR (6 bytes) + one ICONDIRENTRY (16 bytes) per frame + the PNG blobs.
$ico = [System.IO.MemoryStream]::new()
$bw = [System.IO.BinaryWriter]::new($ico)
$bw.Write([uint16]0)               # reserved
$bw.Write([uint16]1)               # type: icon
$bw.Write([uint16]$frames.Count)
$offset = 6 + 16 * $frames.Count
foreach ($f in $frames) {
  $dim = if ($f.Size -ge 256) { 0 } else { $f.Size }   # 0 means 256
  $bw.Write([byte]$dim)
  $bw.Write([byte]$dim)
  $bw.Write([byte]0)               # palette size
  $bw.Write([byte]0)               # reserved
  $bw.Write([uint16]1)             # colour planes
  $bw.Write([uint16]32)            # bits per pixel
  $bw.Write([uint32]$f.Data.Length)
  $bw.Write([uint32]$offset)
  $offset += $f.Data.Length
}
foreach ($f in $frames) { $bw.Write($f.Data) }
$bw.Flush()

$outPath = Join-Path (Get-Location) $Out
[System.IO.File]::WriteAllBytes($outPath, $ico.ToArray())
Write-Host "Wrote $Out ($($frames.Count) frames: $($sizes -join ', '))"
