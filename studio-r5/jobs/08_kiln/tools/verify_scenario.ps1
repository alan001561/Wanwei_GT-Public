param([string]$Godot)
& (Join-Path $PSScriptRoot 'validate.ps1') -Godot $Godot -ScenarioOnly
