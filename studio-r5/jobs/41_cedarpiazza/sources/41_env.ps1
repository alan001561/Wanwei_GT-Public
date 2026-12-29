param([string]$ToolRoot = "")
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$Content41 = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$Job41 = $Content41
$base41 = [IO.DirectoryInfo]::new($Content41)
if ($base41.Name -eq 'R5.41.2' -and $base41.Parent.Name -eq 'handoff' -and $base41.Parent.Parent.Name -eq '41_cedarpiazza') {
    $Job41 = $base41.Parent.Parent.FullName
}
if (-not $ToolRoot) {
    $ToolRoot = $env:CEDAR41_TOOLS
    $parent41 = [IO.DirectoryInfo]::new($Job41)
    while (-not $ToolRoot -and $null -ne $parent41) {
        $probe41 = Join-Path $parent41.FullName '.tools'
        if (Test-Path -LiteralPath (Join-Path $probe41 'godot-4.8')) { $ToolRoot = $probe41 }
        $parent41 = $parent41.Parent
    }
}
    if (-not $ToolRoot -and $env:CEDAR41_ENGINE) { $ToolRoot = Split-Path -Parent $env:CEDAR41_ENGINE }
    if (-not $ToolRoot) { throw '请设置 CEDAR41_TOOLS 或 CEDAR41_ENGINE。' }
$Godot41 = Join-Path $ToolRoot 'godot-4.8/Godot_v4.8-stable_win64_console.exe'
$Blender41 = Join-Path $ToolRoot 'blender-4.5.16/blender-4.5.16-windows-x64/blender.exe'
$Python41 = Join-Path (Split-Path -Parent $Blender41) '4.5/python/bin/python.exe'
if ($env:CEDAR41_ENGINE) { $Godot41 = $env:CEDAR41_ENGINE }
foreach ($d41 in 'tmp','profile','local','blend','reports') {
    [IO.Directory]::CreateDirectory((Join-Path $Job41 "scratch/$d41")) | Out-Null
}
$env:TEMP = Join-Path $Job41 'scratch/tmp'
$env:TMP = $env:TEMP
$env:APPDATA = Join-Path $Job41 'scratch/profile'
$env:LOCALAPPDATA = Join-Path $Job41 'scratch/local'
$env:BLENDER_USER_RESOURCES = Join-Path $Job41 'scratch/blend'
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:PYTHONUTF8 = '1'
$env:OPENBLAS_NUM_THREADS = '1'
$env:OMP_NUM_THREADS = '1'
$env:CEDAR41_HOME = $Job41
Set-Location -LiteralPath $Content41
