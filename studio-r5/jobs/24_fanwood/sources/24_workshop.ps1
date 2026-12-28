param([string]$ToolsRoot='', [switch]$Native)
$ErrorActionPreference='Stop'
$group=[System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (!$ToolsRoot) { $ToolsRoot=Join-Path $group '../../../../../.tools' }
$app=Join-Path $ToolsRoot 'blender-4.5.16/blender-4.5.16-windows-x64'
$scratch=Join-Path $group '.scratch'
foreach ($sub in @('blender','temp','blender/config','blender/scripts','blender/datafiles','blender/extensions')) {
    [void][IO.Directory]::CreateDirectory((Join-Path $scratch $sub))
}
$env:BLENDER_USER_RESOURCES=Join-Path $scratch 'blender'
$env:BLENDER_USER_CONFIG=Join-Path $scratch 'blender/config'
$env:BLENDER_USER_SCRIPTS=Join-Path $scratch 'blender/scripts'
$env:BLENDER_USER_DATAFILES=Join-Path $scratch 'blender/datafiles'
$env:BLENDER_USER_EXTENSIONS=Join-Path $scratch 'blender/extensions'
$env:PYTHONDONTWRITEBYTECODE='1'
$env:TEMP=Join-Path $scratch 'temp'
$env:TMP=$env:TEMP
if ($Native) {
    & (Join-Path $app 'blender.exe') --background --factory-startup --offline-mode --disable-autoexec --python-exit-code 1 --python (Join-Path $PSScriptRoot '24_forms.py') -- --24-blend
} else {
    & (Join-Path $app '4.5/python/bin/python.exe') -B -X utf8 (Join-Path $PSScriptRoot '24_forms.py')
}
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& (Join-Path $PSScriptRoot '24_run.ps1') -Step pack -ToolsRoot $ToolsRoot -Record
exit $LASTEXITCODE
