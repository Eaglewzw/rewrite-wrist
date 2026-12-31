# Convert the desktop preview assets to Mi Band 9 indexed LVGL resources.
# Run in PowerShell on Windows. Only retire standalone badges after packing.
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
# Mi Create reuses resource IDs after 256 files. Precompose 132 pairs,
# keep the seven drink cards as-is and pack the six small goal labels together.
$weekday = '^[pe][1-6]_(?:[1-9]|1[0-8])$'
$captions = @{}
$sources = @{}
foreach ($f in $png) {
    if ($f.BaseName -match '^goal[1-6]$') { continue }
    if ($f.BaseName -match $weekday -and $f.BaseName.StartsWith('e')) {
        $captions['p'+$f.BaseName.Substring(1)] = $f
    } elseif ($f.BaseName -notmatch '^e7_') { $sources[$f.BaseName] = $f }
}
# Sunday reuses p7_3 for a shake and for the alarm. Give each pair its own ID.
# preview.cjs checks the matching web and Lua pose maps before this step.
$html = Get-Content -LiteralPath (Join-Path $PSScriptRoot '../事件预览.html') -Raw -Encoding utf8
$sunday = ConvertFrom-Json -InputObject ([regex]::Match($html,'(?m)^const sundayFrames=(.*)$').Groups[1].Value) -NoEnumerate
if ($sunday.Count -ne 18) { throw 'Invalid Sunday event table' }
for ($i = 0; $i -lt $sunday.Count; $i++) {
    $poses = @($sunday[$i])
    for ($j = 0; $j -lt $poses.Count; $j++) {
        $key = 'p7_' + $poses[$j]
        if ($i -eq 4) {
            $sources['p7_alarm'] = $sources[$key]
            $key = 'p7_alarm'
        }
        $caption = 'e7_' + ($i + 1)
        if ($j -gt 0) { $caption += '_' + $poses[$j] }
        if ($captions.ContainsKey($key)) { throw "Unexpected duplicate pose $key" }
        $captions[$key] = Get-Item -LiteralPath (Join-Path $Source "$caption.png")
    }
}
if ($captions.Count -ne 132 -or @($captions.Keys | Where-Object { -not $sources[$_] }).Count) {
    throw 'Expected 132 portrait/caption pairs'
}
$sources['goals'] = $null
$target = (New-Item -ItemType Directory -Path $Destination -Force).FullName
$size = 0
foreach ($name in ($sources.Keys | Sort-Object)) {
    $f = $sources[$name]
    $bmp = if ($name -eq 'goals') { [Drawing.Bitmap]::new(1152,32) }
           else { [Drawing.Bitmap]::new($f.FullName) }
    try {
        if ($name -eq 'goals') {
            # Each column spans the screen, with 10 px transparent padding on either side.
            $graphics = [Drawing.Graphics]::FromImage($bmp)
            try {
                foreach ($day in 1..6) {
                    $badge = [Drawing.Bitmap]::new((Join-Path $Source "goal$day.png"))
                    try {
                        if ($badge.Width -ne 172 -or $badge.Height -ne 32) { throw "Invalid goal $day" }
                        $graphics.DrawImageUnscaled($badge, [int](10 + ($day - 1) * 192), 0)
                    } finally { $badge.Dispose() }
                }
            } finally { $graphics.Dispose() }
        }
        if ($captions.ContainsKey($name)) {
            $badge = [Drawing.Bitmap]::new($captions[$name].FullName)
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
    [IO.File]::WriteAllBytes((Join-Path $target ($name+'.rle')), $bytes)
    $size += $bytes.Length
}
foreach ($day in 1..6) {
    $legacy = Join-Path $target "goal$day.rle"
    if (Test-Path -LiteralPath $legacy -PathType Leaf) { Remove-Item -LiteralPath $legacy }
}
# Older build directories contain e1_1.rle ... e7_18_D06.rle. Only retire a
# generated badge for which we have both input files and a packed replacement.
foreach ($f in $captions.Values) {
    $legacy = Join-Path $target ($f.BaseName+'.rle')
    if (Test-Path -LiteralPath $legacy -PathType Leaf) { Remove-Item -LiteralPath $legacy }
}
Write-Output ("Packed and checked {0} assets, {1:N0} bytes" -f $sources.Count, $size)
