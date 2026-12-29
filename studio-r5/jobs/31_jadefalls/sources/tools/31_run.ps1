param(
    [ValidateSet('母件','制图','工艺','地貌','声音','编译','校验','实走','烟测','导入','实绘','访客','版本','重建','复测','静态')]
    [string]$Action = '校验',
    [string]$ToolRoot = '',
    [string]$Godot = '',
    [string]$Blender = '',
    [string]$Python = ''
)
$ErrorActionPreference='Stop'
$home31 = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
Set-Location -LiteralPath $home31
if (-not $ToolRoot) {
    $test31 = Get-Item -LiteralPath $home31
    while ($null -ne $test31) {
        $parentTools = Join-Path $test31.FullName '.tools'
        if (Test-Path -LiteralPath (Join-Path $parentTools 'godot-4.8')) {
            $ToolRoot=$parentTools
            break
        }
        $test31=$test31.Parent
    }
}
if ($ToolRoot) {
    if (-not $Godot) { $Godot = Join-Path $ToolRoot 'godot-4.8/Godot_v4.8-stable_win64_console.exe' }
    $blenderRoot=Join-Path $ToolRoot 'blender-4.5.16/blender-4.5.16-windows-x64'
    if (-not $Blender) { $Blender = Join-Path $blenderRoot 'blender.exe' }
    if (-not $Python) { $Python = Join-Path $blenderRoot '4.5/python/bin/python.exe' }
}
if (-not $Godot) { $Godot='godot' }
if (-not $Python) { $Python='python' }
if (-not $Blender) { $Blender='blender' }
$cache31=Join-Path $home31 '_local'
foreach ($folder in @('_local','_local/bcfg','_local/bext','_local/bdata','_local/bscripts','proof/headless')) {
    New-Item -ItemType Directory -Force -Path (Join-Path $home31 $folder) | Out-Null
}
$env:LOCALAPPDATA=$cache31
$env:APPDATA=$cache31
$env:TMP=$cache31
$env:TEMP=$cache31
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
$env:OPENBLAS_NUM_THREADS='1'
$env:OMP_NUM_THREADS='1'
$env:BLENDER_USER_RESOURCES=$cache31
$env:BLENDER_USER_CONFIG=Join-Path $cache31 'bcfg'
$env:BLENDER_USER_EXTENSIONS=Join-Path $cache31 'bext'
$env:BLENDER_USER_DATAFILES=Join-Path $cache31 'bdata'
$env:BLENDER_USER_SCRIPTS=Join-Path $cache31 'bscripts'
[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new($false)
$headless31=@('--headless','--path','project','--log-file',(Join-Path $cache31 '31_godot.log'))
function Invoke-JadeStage([string]$Stage) {
    switch ($Stage) {
        '版本' { & $Godot --headless --version; & $Blender --background --factory-startup --version; & $Python -B -c 'import numpy,sys; print(sys.version,numpy.__version__)' }
        '母件' { & $Blender --background --factory-startup --threads 1 --python-exit-code 1 --python sources/art/31_blender.py }
        '制图' { & $Python -B sources/art/31_layout.py }
        '工艺' { & $Python -B sources/art/31_houses.py }
        '地貌' { & $Python -B sources/art/31_world.py }
        '声音' { & $Python -B sources/audio/31_score.py }
        '静态' { & $Python -B sources/tools/31_audit.py }
        '编译' { & $Godot @headless31 --script res://tests/31_compile.gd }
        '校验' { & $Godot @headless31 --script res://tests/verify.gd }
        '实走' { & $Godot @headless31 --script res://tests/31_traverse.gd }
        '烟测' { & $Godot @headless31 -- --guest --smoke }
        '导入' { & $Godot @headless31 --import }
        '实绘' { & $Godot --path project --rendering-driver opengl3 -- --guest --capture }
        '访客' { & $Godot --path project --rendering-driver opengl3 -- --guest }
    }
    if ($LASTEXITCODE -ne 0) { throw "工序 $Stage 报错，返回码 $LASTEXITCODE" }
}
if ($Action -eq '重建') {
    foreach ($step in @('母件','地貌','声音','编译','校验','烟测','实走','静态')) { Invoke-JadeStage $step }
} elseif ($Action -eq '复测') {
    foreach ($step in @('校验','烟测','实走','静态')) { Invoke-JadeStage $step }
} else { Invoke-JadeStage $Action }
