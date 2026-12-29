# 在组根点入本文件。仅改变本次进程的临时目录和工具定位。
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Work42 = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
if ((Split-Path $Work42 -Leaf) -ne '42_inkreef' -and !(Test-Path -LiteralPath (Join-Path $Work42 'project/project.godot'))) { throw '请选择 42_inkreef 本组工作目录' }
Set-Location -LiteralPath $Work42
$Lookup42 = Get-Item -LiteralPath $Work42
while ($Lookup42 -and !(Test-Path -LiteralPath (Join-Path $Lookup42.FullName '.tools/godot-4.8'))) { $Lookup42=$Lookup42.Parent }
if ($Lookup42) {
    $Godot42 = Join-Path $Lookup42.FullName '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
    $Blender42 = Join-Path $Lookup42.FullName '.tools/blender-4.5.16/blender-4.5.16-windows-x64/blender.exe'
    $Python42 = Join-Path (Split-Path $Blender42 -Parent) '4.5/python/bin/python.exe'
}
if ($env:INK42_GODOT) { $Godot42=$env:INK42_GODOT }
if ($env:INK42_BLENDER) { $Blender42=$env:INK42_BLENDER }
if ($env:INK42_PYTHON) { $Python42=$env:INK42_PYTHON }
foreach ($sub in @('tmp','app','data','home','config','cache')) {
    New-Item -ItemType Directory -Path (Join-Path $Work42 ".local/$sub") -Force | Out-Null
}
$env:TMP = $env:TEMP = Join-Path $Work42 '.local/tmp'
$env:APPDATA = Join-Path $Work42 '.local/app'
$env:LOCALAPPDATA = Join-Path $Work42 '.local/data'
$env:BLENDER_USER_CONFIG = Join-Path $Work42 '.local/config'
$env:BLENDER_USER_RESOURCES = Join-Path $Work42 '.local/home'
$env:BLENDER_USER_EXTENSIONS = Join-Path $Work42 '.local/cache'
$env:PYTHONNOUSERSITE='1'
$env:PYTHONUTF8='1'
$env:PYTHONDONTWRITEBYTECODE='1'
$env:OPENBLAS_NUM_THREADS = $env:MKL_NUM_THREADS = $env:OMP_NUM_THREADS = '1'
$env:GODOT_SILENCE_ROOT_WARNING='1'
