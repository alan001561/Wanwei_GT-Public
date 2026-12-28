$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$moduleRoot = Join-Path $projectRoot "districts\glass_tide\modules\12_salt"
$handoffRoot = Join-Path $jobRoot "delivery\handoff\1.0.0"

$required = @(
    (Join-Path $projectRoot "project.godot"),
    (Join-Path $projectRoot "demo.tscn"),
    (Join-Path $projectRoot "demo.gd"),
    (Join-Path $moduleRoot "module.tscn"),
    (Join-Path $moduleRoot "module.gd"),
    (Join-Path $handoffRoot "ready.json"),
    (Join-Path $handoffRoot "tiles\index.json")
)
$missing = @($required | Where-Object { -not (Test-Path -LiteralPath $_) })
if ($missing.Count -gt 0) {
    throw ("missing delivery files: " + ($missing -join ", "))
}

$tileDirs = Get-ChildItem -Path (Join-Path $handoffRoot "tiles") -Directory | Where-Object { $_.Name -match "^x\d{3}_z\d{3}$" }
if ($tileDirs.Count -ne 4) {
    throw ("unexpected tile count: {0}" -f $tileDirs.Count)
}
foreach ($tile in $tileDirs) {
    $height = Join-Path $tile.FullName "height_mm.i32"
    $edges = Join-Path $tile.FullName "edges.json"
    if (-not (Test-Path -LiteralPath $height) -or (Get-Item -LiteralPath $height).Length -ne 264196) {
        throw ("unexpected height file size: " + $height)
    }
    if (-not (Test-Path -LiteralPath $edges)) {
        throw ("missing edge record: " + $edges)
    }
    $edgeRecord = Get-Content -Raw -LiteralPath $edges | ConvertFrom-Json
    if ($edgeRecord.version -ne 1 -or $edgeRecord.has_ground -ne $true) {
        throw ("invalid edge record fields: " + $edges)
    }
    foreach ($side in @("N", "E", "S", "W")) {
        if (-not $edgeRecord.edges.$side.edge_id -or -not $edgeRecord.edges.$side.material_sha256 -or -not $edgeRecord.edges.$side.normal_sha256) {
            throw ("incomplete edge summary: {0} {1}" -f $edges, $side)
        }
    }
}

$moduleText = Get-Content -Raw -LiteralPath (Join-Path $moduleRoot "module.gd")
foreach ($signature in @("set_focus", "set_night", "set_low_detail", "floor_height", "blocked", "anchors")) {
    if ($moduleText -notmatch ("func\s+" + $signature + "\s*\(")) {
        throw ("missing module interface: " + $signature)
    }
}
if ($moduleText -match "(?i)placeholder|todo|fixme|默认材质|占位") {
    throw "forbidden placeholder text found in module source"
}

$ready = Get-Content -Raw -LiteralPath (Join-Path $handoffRoot "ready.json") | ConvertFrom-Json
foreach ($file in $ready.files) {
    $target = Join-Path $handoffRoot ($file.path.Replace("/", "\"))
    if (-not (Test-Path -LiteralPath $target)) {
        throw ("ready.json points to missing file: " + $file.path)
    }
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $target).Hash.ToLowerInvariant()
    if ($hash -ne $file.sha256 -or (Get-Item -LiteralPath $target).Length -ne $file.bytes) {
        throw ("ready.json hash or size mismatch: " + $file.path)
    }
}

$godot = Get-Command godot -ErrorAction SilentlyContinue
if ($godot) {
    & $godot.Source --headless --path $projectRoot --editor --quit
    if ($LASTEXITCODE -ne 0) {
        throw "Godot editor headless validation failed."
    }
    Write-Output "Godot editor headless validation: PASS"
} else {
    Write-Output "Godot executable not found; static delivery validation completed."
}

Write-Output ("Static delivery validation: PASS | tiles={0} | handoff_files={1}" -f $tileDirs.Count, $ready.files.Count)
