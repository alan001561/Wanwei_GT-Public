param(
    [string]$JobRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$Godot = 'godot',
    [switch]$Check
)
$ErrorActionPreference = 'Stop'
$project = Join-Path $JobRoot 'project'
$arguments = @('--headless', '--disable-render-loop','--path',$project,
    '--log-file',(Join-Path $project 'demo\tiles.log'),'--script','res://demo/tiles.gd')
if (-not $Check) {
    if (-not (Test-Path -LiteralPath (Join-Path $JobRoot '..\..\.stage-open') -PathType Leaf)) {
        throw 'GT2 stage closed'
    }
    $arguments += @('--','--regenerate')
}
& $Godot @arguments
if ($LASTEXITCODE -ne 0) { throw 'Tile validation failed' }
