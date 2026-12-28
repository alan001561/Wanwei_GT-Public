param([string]$Godot, [switch]$ScenarioOnly, [switch]$Rebuild)
$ErrorActionPreference = 'Stop'
$job = Split-Path -Parent $PSScriptRoot
$project = Join-Path $job 'project'
if (!$Godot) {
    $directory = Get-Item -LiteralPath $job
    while ($directory) {
        $candidate = Join-Path $directory.FullName '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
        if (Test-Path -LiteralPath $candidate) {
            $Godot = $candidate
            break
        }
        $directory = $directory.Parent
    }
    if (!$Godot) { $Godot = (Get-Command godot).Source }
}
function Invoke-KilnTest([string]$Expected, [string[]]$Options) {
    $result = & $Godot --headless --log-file (Join-Path $project 'demo/check.log') --path $project --quit-after 30 @Options 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or $result -match 'ERROR:|WARNING:|FAIL ' -or $result -notmatch $Expected) {
        throw $result
    }
    Write-Output $result.Trim()
}
if ($Rebuild) {
    if (!(Test-Path -LiteralPath (Join-Path $job '../../.stage-open'))) { throw 'Stage closed' }
    Invoke-KilnTest 'seams=4 failures=0' @('--script','res://demo/terrain_test.gd','--','--rebuild')
    return
}
if (!$ScenarioOnly) {
    Invoke-KilnTest 'seams=4 failures=0' @('--script','res://demo/terrain_test.gd')
    Invoke-KilnTest 'floor_ocean=true blocked_cover=true open_route=false' @()
}
Invoke-KilnTest 'triangles=\d+ failures=0' @('--script','res://demo/check.gd')
