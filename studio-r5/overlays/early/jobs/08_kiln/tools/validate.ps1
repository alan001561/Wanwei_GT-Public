$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root "project"
$module = Join-Path $project "districts\glass_tide\modules\08_kiln"
$tileRoot = Join-Path $module "data\tiles"

& (Join-Path $PSScriptRoot "build_tile_data.ps1")

$required = @(
    (Join-Path $project "project.godot"),
    (Join-Path $project "main.tscn"),
    (Join-Path $project "districts\glass_tide\modules\08_kiln\module.tscn"),
    (Join-Path $module "kiln_module.gd"),
    (Join-Path $module "module_contract.json"),
    (Join-Path $root "README.md"),
    (Join-Path $root "production_notes.md"),
    (Join-Path $root "camera_walkthrough.md"),
    (Join-Path $module "data\tiles\index.json")
)
foreach ($path in $required) {
    if (-not (Test-Path -LiteralPath $path)) {
        throw "missing required file: $path"
    }
}

$tileDirs = Get-ChildItem -LiteralPath $tileRoot -Directory | Where-Object { $_.Name -match '^x\d{3}_z\d{3}$' }
if ($tileDirs.Count -ne 4) {
    throw "expected 4 terrain tiles, got $($tileDirs.Count)"
}
foreach ($tileDir in $tileDirs) {
    $heightPath = Join-Path $tileDir.FullName "height_mm.i32"
    $edgePath = Join-Path $tileDir.FullName "edges.json"
    if ((Get-Item -LiteralPath $heightPath).Length -ne 264196) {
        throw "height byte count mismatch: $heightPath"
    }
    $edges = Get-Content -LiteralPath $edgePath -Raw | ConvertFrom-Json
    if ($edges.version -ne 1 -or -not $edges.has_ground) {
        throw "edge contract mismatch: $edgePath"
    }
    foreach ($key in @("N", "E", "S", "W")) {
        $edge = $edges.edges.$key
        if ($edge.material_sha256.Length -ne 64 -or $edge.normal_sha256.Length -ne 64) {
            throw "edge hash mismatch: $edgePath $key"
        }
    }
}

$banned = rg -n -i "placeholder|todo|fixme|default material|占位|现实地名|现代设备" $root -g "*.gd" -g "*.md" -g "*.tscn" -g "*.json" 2>$null
if ($LASTEXITCODE -eq 0 -and $banned) {
    throw "banned text found:`n$($banned -join "`n")"
}

$repoRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $root))
$godot = Join-Path $repoRoot ".tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
if (-not (Test-Path -LiteralPath $godot)) {
    $godot = Get-Command godot -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
}
if (-not $godot) {
    throw "Godot executable not found"
}

& $godot --headless --path $project --editor --quit
if ($LASTEXITCODE -ne 0) {
    throw "Godot editor parse check failed"
}

$runtimeOutput = & $godot --headless --path $project --quit-after 4 2>&1
if ($LASTEXITCODE -ne 0 -or ($runtimeOutput -match "SCRIPT ERROR|ERROR: Condition")) {
    throw "Godot runtime smoke check failed"
}

Write-Output "08_kiln validation: PASS"
Write-Output ("tiles={0} | height_bytes=264196_each | module_api=6 | gates=2" -f $tileDirs.Count)
