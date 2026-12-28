param([string]$Godot = $env:GODOT_BIN)
# Staging only. The coordinator owns snapshots and manifests.
& (Join-Path $PSScriptRoot 'validate.ps1') -Godot $Godot
