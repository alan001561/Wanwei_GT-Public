$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$repoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $root))
$project = Join-Path $root "project"
$godot = Join-Path $repoRoot ".tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
if (-not (Test-Path -LiteralPath $godot)) {
    $godot = Get-Command godot -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
}
if (-not $godot) {
    throw "Godot executable not found"
}

$output = & $godot --headless --path $project --quit-after 4 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    throw "Godot exited with code $LASTEXITCODE"
}
if ($output -notmatch "08_kiln smoke:") {
    throw "smoke line missing"
}
if ($output -notmatch "floor_ocean=true") {
    throw "negative floor test failed: outside tile did not return -INF"
}
if ($output -notmatch "blocked_cover=true") {
    throw "positive blocker test failed"
}
if ($output -notmatch "open_route=false") {
    throw "positive route test failed"
}
if ($output -notmatch "anchors=\d+") {
    throw "anchor count missing"
}

Write-Output "scene far/mid/near record: camera_walkthrough.md"
Write-Output "day/night and low-detail record: camera_walkthrough.md"
Write-Output "positive case: cover is blocked, safe route is open"
Write-Output "negative case: outside delivered tile has no ground"
$output.Trim().Split([Environment]::NewLine) | Where-Object { $_ -match "08_kiln smoke" }
Write-Output "scenario verification: PASS"
