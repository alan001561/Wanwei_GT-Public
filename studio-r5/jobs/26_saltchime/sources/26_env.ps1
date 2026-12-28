param([string]$ProjectTools = '', [string]$Worker = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$Base = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (!$ProjectTools) {
    $walk = [System.IO.DirectoryInfo]::new($Base)
    while ($walk -and !(Test-Path -LiteralPath (Join-Path $walk.FullName '.tools/godot-4.8'))) { $walk = $walk.Parent }
    if ($walk) { $ProjectTools = Join-Path $walk.FullName '.tools' }
}
$LocalArea = Join-Path $Base '.local'
foreach ($path in @('temp','engine','validation','config','data','cache','scripts','extensions','resources')) {
    New-Item -ItemType Directory -Path (Join-Path $LocalArea $path) -Force | Out-Null
}
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
$env:TEMP=$env:TMP=Join-Path $LocalArea 'temp'
$env:HOME=$env:APPDATA=$env:LOCALAPPDATA=$LocalArea
$env:BLENDER_USER_CONFIG=Join-Path $LocalArea 'config'
$env:BLENDER_USER_EXTENSIONS=Join-Path $LocalArea 'extensions'
$env:BLENDER_USER_RESOURCES=Join-Path $LocalArea 'resources'
$env:BLENDER_USER_DATAFILES=Join-Path $LocalArea 'data'
$env:BLENDER_USER_SCRIPTS=Join-Path $LocalArea 'scripts'
$env:OPENBLAS_NUM_THREADS='1'
$env:OMP_NUM_THREADS='1'
$env:NUMEXPR_NUM_THREADS='1'
$Godot = Join-Path $LocalArea 'engine/Godot_v4.8-stable_win64_console.exe'
if (!$Worker -and !(Test-Path -LiteralPath $Godot) -and $ProjectTools) {
    foreach ($file in @('Godot_v4.8-stable_win64.exe','Godot_v4.8-stable_win64_console.exe')) {
        Copy-Item -LiteralPath (Join-Path $ProjectTools "godot-4.8/$file") -Destination (Join-Path $LocalArea 'engine')
    }
}
if ($Worker) { $Godot = $Worker }
if (!(Test-Path -LiteralPath (Join-Path $LocalArea 'engine/_sc_'))) {
    New-Item -ItemType File -Path (Join-Path $LocalArea 'engine/_sc_') | Out-Null
}
$KitLocal=Join-Path $LocalArea 'kit/blender-4.5.16-windows-x64'
if ($ProjectTools -or (Test-Path -LiteralPath $KitLocal)) {
    if ($ProjectTools) { $BlenderDir=Join-Path $ProjectTools 'blender-4.5.16/blender-4.5.16-windows-x64' }
    if (Test-Path -LiteralPath (Join-Path $KitLocal '4.5/python/bin/python.exe')) { $BlenderDir = $KitLocal }
    $Blender=Join-Path $BlenderDir 'blender.exe'
    $Python=Join-Path $BlenderDir '4.5/python/bin/python.exe'
}
