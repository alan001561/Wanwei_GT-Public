$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$godotCandidates = @(
    (Join-Path $jobRoot "..\..\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"),
    (Join-Path $jobRoot ".tools\godot-4.8\Godot_v4.8-stable_win64_console.exe")
)
$godot = $godotCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
$handoffRoot = Join-Path $jobRoot "handoff\v0.1.1"

if (-not (Test-Path -LiteralPath $godot)) {
    throw "Godot executable not found: $godot"
}
if (-not (Test-Path -LiteralPath $projectRoot)) {
    throw "Demo project not found."
}

& $godot --headless --path $projectRoot --editor --quit
if ($LASTEXITCODE -ne 0) {
    throw "Godot editor headless validation failed."
}

& $godot --headless --path $projectRoot --quit-after 4
if ($LASTEXITCODE -ne 0) {
    throw "Godot runtime smoke test failed."
}

$tiles = Get-ChildItem -LiteralPath (Join-Path $handoffRoot "tiles") -Directory -Filter "x*_z*"
if ($tiles.Count -ne 64) {
    throw "Unexpected tile count: $($tiles.Count), expected 64."
}
foreach ($tile in $tiles) {
    $height = Join-Path $tile.FullName "height_mm.i32"
    $edges = Join-Path $tile.FullName "edges.json"
    if ((Get-Item -LiteralPath $height).Length -ne 264196) {
        throw "Unexpected height file size: $height"
    }
    if (-not (Test-Path -LiteralPath $edges)) {
        throw "Missing edge record: $edges"
    }
}

& $godot --headless --path $projectRoot --script "res://tools/verify_harbor.gd" -- --handoff "res://../handoff/v0.1.1" --report "res://../handoff/v0.1.1/validation_report.json"
if ($LASTEXITCODE -ne 0) {
    throw "Verification script reported failure."
}

Write-Output "02_harbor validation: PASS"
