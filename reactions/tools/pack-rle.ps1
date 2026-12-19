# Convert the desktop preview assets to Mi Band 9 indexed LVGL resources.
# Run in PowerShell on Windows. Only matching .rle files in the target are replaced.
param(
    [string]$Source = (Join-Path $PSScriptRoot '../assets'),
    [string]$Destination = (Join-Path $PSScriptRoot '../app/lua')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if (-not ('Rewrite.IndexedRle' -as [type])) {
    Add-Type -Path (Join-Path $PSScriptRoot 'IndexedRle.cs')
}
$inputs = @(Get-ChildItem -LiteralPath $Source -Filter '*.png' -File | Sort-Object Name)
if (!$inputs.Count) { throw "No PNGs in $Source" }
$target = (New-Item -ItemType Directory -Path $Destination -Force).FullName
$size = 0
foreach ($f in $inputs) {
    $bmp = [Drawing.Bitmap]::new($f.FullName)
    try {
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
Write-Output ("Packed and checked {0} assets, {1:N0} bytes" -f $inputs.Count, $size)
