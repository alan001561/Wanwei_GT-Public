param([string]$ToolRoot = '')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$Job33 = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
Set-Location -LiteralPath $Job33
if (!$ToolRoot) {
    $lookup = [IO.DirectoryInfo]::new($Job33)
    while ($lookup -and !(Test-Path -LiteralPath (Join-Path $lookup.FullName '.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe'))) {
        $lookup = $lookup.Parent
    }
    if (!$lookup) {throw '请指定装有本项目 Godot 和 Blender 的工具目录。'}
    $ToolRoot = Join-Path $lookup.FullName '.tools'
}
$Godot33 = Join-Path $ToolRoot 'godot-4.8\Godot_v4.8-stable_win64_console.exe'
$Blender33 = Join-Path $ToolRoot 'blender-4.5.16\blender-4.5.16-windows-x64\blender.exe'
$Python33 = Join-Path $ToolRoot 'blender-4.5.16\blender-4.5.16-windows-x64\4.5\python\bin\python.exe'
foreach ($key33 in @('APPDATA','LOCALAPPDATA','TEMP','USERPROFILE','BLENDER_USER_CONFIG','BLENDER_USER_DATAFILES','BLENDER_USER_SCRIPTS')) {
    $dir33 = Join-Path $Job33 ('.isolate\' + $key33)
    [void][IO.Directory]::CreateDirectory($dir33)
    [Environment]::SetEnvironmentVariable($key33,$dir33,'Process')
}
$env:TMP=$env:TEMP
$env:HOME=$env:USERPROFILE
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
$env:OPENBLAS_NUM_THREADS='1'
$env:OMP_NUM_THREADS='1'
$env:MKL_NUM_THREADS='1'
$env:NUMEXPR_NUM_THREADS='1'
