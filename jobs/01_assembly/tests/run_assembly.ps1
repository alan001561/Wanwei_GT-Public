param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [ValidateSet('local','empty','fixture','harbor','route','all')][string]$Mode = 'local'
)
$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $Godot).Path
$group = Split-Path -Parent $PSScriptRoot
$jobs = Split-Path -Parent $group
$gate = Join-Path (Split-Path -Parent $jobs) '.stage-open'
function Assert-Open {
    if (!(Test-Path -LiteralPath $gate -PathType Leaf)) { throw 'GT2 stage closed' }
}
Assert-Open
$caseName = 'case-' + [guid]::NewGuid().ToString('N')
$caseDir = (New-Item -ItemType Directory -Path (Join-Path $PSScriptRoot $caseName)).FullName
$oldRoaming = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
try {
    # Never import or run in a source project. Only disposable test fixtures here.
    $env:APPDATA = $caseDir
    $env:LOCALAPPDATA = $caseDir
    $district = 'project/districts/glass_tide'
    $gt = (New-Item -ItemType Directory -Path (Join-Path $caseDir 'districts/glass_tide')).FullName
    $modules = (New-Item -ItemType Directory -Path (Join-Path $gt 'modules')).FullName
    Copy-Item -LiteralPath (Join-Path $group 'project/project.godot') -Destination $caseDir
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'assembly_test.gd') -Destination $caseDir
    foreach ($file in 'glass_tide_island.gd','glass_tide_streamer.gd','island.tscn') {
        Copy-Item -LiteralPath (Join-Path $group "$district/$file") -Destination $gt
    }
    if ($Mode -eq 'local') {
        Get-ChildItem -LiteralPath (Join-Path $group "$district/modules") -Directory |
            Copy-Item -Recurse -Destination $modules
    }
    if ($Mode -in 'harbor','route','all') {
        foreach ($job in Get-ChildItem -LiteralPath $jobs -Directory) {
            if ($job.Name -notmatch '^(0[2-9]|1[0-4])_') { continue }
            if ($Mode -eq 'harbor' -and $job.Name -notmatch '^(02|13|14)_') { continue }
            if ($Mode -eq 'route' -and $job.Name -notmatch '^(02|03|04|13)_') { continue }
            Assert-Open
            $source = Join-Path $job.FullName "$district/modules/$($job.Name)"
            Copy-Item -LiteralPath $source -Recurse -Destination $modules
        }
    }
    Assert-Open
    $output = & $engine --headless --path $caseDir --log-file (Join-Path $caseDir 'engine.log') --quit-after 300 --script res://assembly_test.gd -- $Mode 2>&1
    $status = $LASTEXITCODE
    $output | Where-Object { $_ -match '^Godot Engine|^PASS |^CHECK |^ERROR:' } |
        Select-Object -Unique -First 24
    $output | Where-Object { $_ -match '^SCRIPT ERROR:|^\s+at: .*res://' } |
        Select-Object -Unique -First 16
    if ($status -ne 0 -or !($output -match '^PASS assembly') -or ($output -match 'SCRIPT ERROR:|^ERROR:')) {
        throw "Assembly check failed ($Mode, exit $status)"
    }
} finally {
    $env:APPDATA = $oldRoaming
    $env:LOCALAPPDATA = $oldLocal
    $target = (Resolve-Path -LiteralPath $caseDir).Path
    if ((Test-Path -LiteralPath $gate -PathType Leaf) -and (Split-Path -Parent $target) -eq (Resolve-Path -LiteralPath $PSScriptRoot).Path -and (Split-Path -Leaf $target) -eq $caseName) {
        Remove-Item -LiteralPath $target -Recurse -Force
    }
}
