param([string]$Compiler='D:\Programs\Mi Create\compiler\compile.exe')
$ErrorActionPreference='Stop'
$dir=(Resolve-Path $PSScriptRoot).Path
Push-Location (Split-Path -Parent $dir)
try {
    & node .\reactions\tools\render.cjs
    if($LASTEXITCODE){ throw 'Rendering failed' }
    & node .\reactions\tools\preview.cjs
    if($LASTEXITCODE){ throw 'Preview failed' }
    & "$dir\tools\pack-rle.ps1" -Source "$dir\assets" -Destination "$dir\app\lua"
    & texlua reactions/tools/test.lua --files
    if($LASTEXITCODE){ throw 'Test failed' }
    $name='RewriteReact'
    $project=Join-Path $dir "$name.fprj"
    $output=Join-Path $dir 'output'
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    $face=Join-Path $output "$name.face"
    $id=([xml](Get-Content -LiteralPath $project -Raw)).FaceProject.Id
    if($id -notmatch '^\d{9}$'){ throw 'Invalid face ID' }
    $log=& $Compiler -b $project $output "$name.face" 1461256429
    $log
    if($LASTEXITCODE -or !($log -match 'No Errors')){throw 'Build failed'}
    $data=[IO.File]::ReadAllBytes($face)
    if($data[0] -ne 90 -or $data[1] -ne 165){throw 'Unexpected format'}
    # Mi Create applies the nine-digit project ID after EasyFace finishes.
    [Text.Encoding]::ASCII.GetBytes($id).CopyTo($data,40)
    [IO.File]::WriteAllBytes($face,$data)
    $payload=[Text.Encoding]::Latin1.GetString($data)
    foreach($f in (Get-ChildItem "$dir\app\lua" -File)){
        if(!$payload.Contains("lua/"+$f.Name) -or !$payload.Contains([Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes($f.FullName)))){
            throw ("Missing content: "+$f.Name)
        }
    }
    "Verified $face ($($data.Length) bytes, id $id)"
} finally {Pop-Location}
