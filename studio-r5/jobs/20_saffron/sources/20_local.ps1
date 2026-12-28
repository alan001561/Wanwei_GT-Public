# 点导入到复测进程。所有环境变量只在本进程和本进程的子进程中生效。
$ErrorActionPreference = 'Stop'
$JobRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$ToolRoot = [System.IO.Path]::GetFullPath((Join-Path $JobRoot '../../../../../.tools'))
if ((Split-Path -Leaf (Split-Path -Parent $JobRoot)) -eq 'handoff') {
    $ToolRoot = [System.IO.Path]::GetFullPath((Join-Path $JobRoot '../../../../../../../.tools'))
}
$Godot20 = Join-Path $ToolRoot 'godot-4.8/Godot_v4.8-stable_win64_console.exe'
$Blender20 = Join-Path $ToolRoot 'blender-4.5.16/blender-4.5.16-windows-x64/blender.exe'
$Lab20 = Join-Path $JobRoot 'lab'
foreach ($d in @('tmp','roaming','local','user','profile','blender')) {
    [void][System.IO.Directory]::CreateDirectory((Join-Path $Lab20 $d))
}
$env:TEMP = Join-Path $Lab20 'tmp'
$env:TMP = $env:TEMP
$env:APPDATA = Join-Path $Lab20 'roaming'
$env:LOCALAPPDATA = Join-Path $Lab20 'local'
$env:USERPROFILE = Join-Path $Lab20 'profile'
$env:BLENDER_USER_RESOURCES = Join-Path $Lab20 'blender'
$env:PYTHONDONTWRITEBYTECODE = '1'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
Set-Location -LiteralPath $JobRoot
