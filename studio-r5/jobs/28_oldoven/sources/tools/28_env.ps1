# 在本区工作根内点调用。只改当前进程环境，不安装、不写入注册表。
param([string]$ToolsRoot = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OvenHome = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\..')).Path
if (-not (Test-Path -LiteralPath (Join-Path $OvenHome 'project\project.godot'))) { throw '未找到窑乡独立项目。' }
if (-not $ToolsRoot) {
    $cursor = Get-Item -LiteralPath $OvenHome
    while ($cursor -and -not (Test-Path -LiteralPath (Join-Path $cursor.FullName '.tools\godot-4.8'))) { $cursor = $cursor.Parent }
    if (-not $cursor) { throw '请通过 -ToolsRoot 传入本机工具所在目录。' }
    $ToolsRoot = Join-Path $cursor.FullName '.tools'
}
$Godot28 = Join-Path $ToolsRoot 'godot-4.8\Godot_v4.8-stable_win64_console.exe'
$Blender28 = Join-Path $ToolsRoot 'blender-4.5.16\blender-4.5.16-windows-x64\blender.exe'
$Python28 = Join-Path (Split-Path -Parent $Blender28) '4.5\python\bin\python.exe'
foreach ($part in @('user','local','temp','blend','logs')) {
    [void](New-Item -ItemType Directory -Force -Path (Join-Path $OvenHome ".lab\$part"))
}
$env:APPDATA = Join-Path $OvenHome '.lab\user'
$env:LOCALAPPDATA = Join-Path $OvenHome '.lab\local'
$env:TEMP = Join-Path $OvenHome '.lab\temp'
$env:TMP = $env:TEMP
$env:BLENDER_USER_RESOURCES = Join-Path $OvenHome '.lab\blend'
$env:PYTHONPYCACHEPREFIX = Join-Path $OvenHome '.lab\temp\pycache'
$env:PYTHONDONTWRITEBYTECODE='1'
$env:OPENBLAS_NUM_THREADS = '1'
$env:OMP_NUM_THREADS = '1'
$env:PYTHONUTF8='1'
$env:PYTHONIOENCODING='utf-8'

function Invoke-OvenSceneCheck {
    param([string]$Script = 'verify', [string[]]$Parameters = @())
    if ($Script -notmatch '^[A-Za-z0-9_]+$') { throw '脚本名无效' }
    $Log = Join-Path $OvenHome ".lab\logs\28_$Script.log"
    & $Godot28 --headless --path (Join-Path $OvenHome 'project') --log-file $Log --script "res://tests/$Script.gd" -- @Parameters
    if ($LASTEXITCODE -ne 0) { throw "窑乡验证退出码 $LASTEXITCODE" }
}
