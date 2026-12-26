# Convert the desktop preview assets to Mi Band 9 indexed LVGL resources.
# Run in PowerShell on Windows. Remove legacy standalone weekday badges after packing.
param(
    [string]$Source = (Join-Path $PSScriptRoot '../assets'),
    [string]$Destination = (Join-Path $PSScriptRoot '../app/lua')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if (-not ('Rewrite.IndexedRle' -as [type])) {
    Add-Type -Path (Join-Path $PSScriptRoot 'IndexedRle.cs')
}
$png = @(Get-ChildItem -LiteralPath $Source -Filter '*.png' -File | Sort-Object Name)
# Mi Create reuses resource IDs after 256 files. Monday-Saturday each have one
# caption per pose, so bake those pairs into a single native-size image.
# Sunday shares poses across events and keeps its separate captions.
$weekday = '^[pe][1-6]_(?:[1-9]|1[0-8])$'
$captions = @{}
$inputs = foreach ($f in $png) {
    if ($f.BaseName -match $weekday -and $f.BaseName.StartsWith('e')) {
        $captions['p'+$f.BaseName.Substring(1)] = $f
    } else { $f }
}
if ($captions.Count -ne 108 -or @($inputs | Where-Object { $captions.ContainsKey($_.BaseName) }).Count -ne 108) {
    throw 'Expected 108 weekday portrait/caption pairs'
}
$target = (New-Item -ItemType Directory -Path $Destination -Force).FullName
$size = 0
foreach ($f in $inputs) {
    $bmp = [Drawing.Bitmap]::new($f.FullName)
    try {
        if ($captions.ContainsKey($f.BaseName)) {
            $badge = [Drawing.Bitmap]::new($captions[$f.BaseName].FullName)
            try {
                if ($bmp.Width -ne 192 -or $bmp.Height -ne 280 -or $badge.Width -ne 172 -or $badge.Height -ne 32) {
                    throw "Unexpected portrait or caption size for $($f.Name)"
                }
                # On the 192 x 490 dial: portrait starts at y=106, badge at y=350.
                $graphics = [Drawing.Graphics]::FromImage($bmp)
                try { $graphics.DrawImageUnscaled($badge, 10, 244) }
                finally { $graphics.Dispose() }
            } finally { $badge.Dispose() }
        }
        $rect = [Drawing.Rectangle]::new(0,0,$bmp.Width,$bmp.Height)
        $lock = $bmp.LockBits($rect, [Drawing.Imaging.ImageLockMode]::ReadOnly,
                             [Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            $bytes = [Rewrite.IndexedRle]::Encode($lock.Scan0, $lock.Stride, $bmp.Width, $bmp.Height)
        } finally { $bmp.UnlockBits($lock) }
    } finally { $bmp.Dispose() }
    [IO.File]::WriteAllBytes((Join-Path $target ($f.BaseName+'.rle')), $bytes)
    $size += $bytes.Length
}
# Older build directories contain e1_1.rle ... e6_18.rle. Only retire a
# generated badge for which we have both input files and a packed replacement.
foreach ($f in $captions.Values) {
    $legacy = Join-Path $target ($f.BaseName+'.rle')
    if (Test-Path -LiteralPath $legacy -PathType Leaf) { Remove-Item -LiteralPath $legacy }
}
Write-Output ("Packed and checked {0} assets, {1:N0} bytes" -f $inputs.Count, $size)
