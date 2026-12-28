# By default each export gets a fresh directory in gt2/build/arch-r2.
# -OutputDir names the new directory that will contain the four xNNN_zNNN folders.
param(
    [Alias('OutDir')][string]$OutputDir,
    [string]$Godot
)
$ErrorActionPreference = 'Stop'
$options = @('generate')
if ($OutputDir) { $options += @('--output', $OutputDir) }
if ($Godot) { $options += @('--godot', $Godot) }
& python -B -X utf8 (Join-Path $PSScriptRoot 'arch_tiles.py') @options
if ($LASTEXITCODE -ne 0) { throw "09_arch export failed ($LASTEXITCODE)" }
