# Resample in isolation, compare with assembly, then run the physics and demo tests.
# Optionally check an existing export with -TilesRoot <path from generate_tiles.ps1>.
param(
    [string]$Godot,
    [Alias('OutputDir')][string]$TilesRoot
)
$ErrorActionPreference = 'Stop'
$options = @('validate')
if ($TilesRoot) { $options += @('--tiles', $TilesRoot) }
if ($Godot) { $options += @('--godot', $Godot) }
& python -B -X utf8 (Join-Path $PSScriptRoot 'arch_tiles.py') @options
if ($LASTEXITCODE -ne 0) { throw "09_arch validation failed ($LASTEXITCODE)" }
