param([string]$ToolRoot = $env:WW35_TOOLS)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$Job35 = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (-not $ToolRoot) {
    $ToolRoot = [System.IO.Path]::GetFullPath((Join-Path $Job35 '..\..\..\..\..\.tools'))
}
$Godot35 = Join-Path $ToolRoot 'godot-4.8\Godot_v4.8-stable_win64_console.exe'
$Blender35 = Join-Path $ToolRoot 'blender-4.5.16\blender-4.5.16-windows-x64\blender.exe'
$Python35 = Join-Path (Split-Path -Parent $Blender35) '4.5\python\bin\python.exe'
$Project35 = Join-Path $Job35 'project'
foreach ($directory in @('roaming','local','tmp','settings','home','logs')) {
    [System.IO.Directory]::CreateDirectory((Join-Path $Job35 ".sandbox\$directory")) | Out-Null
}
$env:APPDATA = Join-Path $Job35 '.sandbox\roaming'
$env:LOCALAPPDATA = Join-Path $Job35 '.sandbox\local'
$env:TEMP = Join-Path $Job35 '.sandbox\tmp'
$env:TMP = $env:TEMP
$env:BLENDER_USER_RESOURCES = Join-Path $Job35 '.sandbox\settings'
$env:BLENDER_USER_CONFIG = Join-Path $Job35 '.sandbox\settings'
$env:PYTHONUTF8 = '1'
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:OPENBLAS_NUM_THREADS = '1'
$env:OMP_NUM_THREADS = '1'
function Invoke-Godot35 {
    param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Arguments)
    & $Godot35 --headless --path $Project35 --log-file (Join-Path $Job35 ".sandbox\logs\35_$PID.log") @Arguments
    if ($LASTEXITCODE -ne 0) {throw "Godot 35 退出码 $LASTEXITCODE"}
}
