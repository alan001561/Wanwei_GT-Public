$ErrorActionPreference = "Stop"

$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$handoffRoot = Join-Path $jobRoot "handoff\0.1.0"
$terrainRoot = Join-Path $jobRoot "terrain\tiles"
$handoffTilesRoot = Join-Path $handoffRoot "tiles"
$workspaceRoot = Split-Path (Split-Path (Split-Path $jobRoot -Parent) -Parent) -Parent

$required = @(
    "README.md",
    "project\project.godot",
    "project\main.tscn",
    "project\scripts\demo.gd",
    "project\districts\glass_tide\modules\07_glacier\module.tscn",
    "project\districts\glass_tide\modules\07_glacier\glacier_module.gd",
    "tools\build_handoff.ps1",
    "tools\run_demo.ps1"
)
foreach ($relative in $required) {
    $path = Join-Path $jobRoot $relative
    if (-not (Test-Path -LiteralPath $path)) {
        throw "缺失文件: $relative"
    }
}

$expectedBytes = 257 * 257 * 4
foreach ($tile in @("x063_z025", "x064_z025", "x063_z026", "x064_z026")) {
    $heightPath = Join-Path $terrainRoot "$tile\height_mm.i32"
    $edgePath = Join-Path $terrainRoot "$tile\edges.json"
    $handoffHeightPath = Join-Path $handoffTilesRoot "$tile\height_mm.i32"
    $handoffEdgePath = Join-Path $handoffTilesRoot "$tile\edges.json"
    if (-not (Test-Path -LiteralPath $heightPath)) {
        throw "缺失地形文件: $heightPath"
    }
    if ((Get-Item -LiteralPath $heightPath).Length -ne $expectedBytes) {
        throw "高程文件大小错误: $tile"
    }
    if (-not (Test-Path -LiteralPath $handoffHeightPath) -or -not (Test-Path -LiteralPath $handoffEdgePath)) {
        throw "handoff 缺少地形交付文件: $tile"
    }
    $edge = Get-Content -LiteralPath $edgePath -Raw | ConvertFrom-Json
    if ($edge.version -ne 1) {
        throw "接缝摘要版本错误: $tile"
    }
    foreach ($side in @("N", "E", "S", "W")) {
        $entry = $edge.edges.$side
        if ($null -eq $entry -or $entry.order -ne 257 -or $entry.roads.Count -ne 0) {
            throw "接缝摘要错误: $tile $side"
        }
    }
}

if (-not (Test-Path -LiteralPath (Join-Path $handoffRoot "ready.json"))) {
    & (Join-Path $PSScriptRoot "build_handoff.ps1")
}
$ready = Get-Content -LiteralPath (Join-Path $handoffRoot "ready.json") -Raw | ConvertFrom-Json
foreach ($entry in $ready.files) {
    $filePath = Join-Path $handoffRoot ($entry.path.Replace("/", "\"))
    if (-not (Test-Path -LiteralPath $filePath)) {
        throw "ready.json 引用的文件不存在: $($entry.path)"
    }
}

$godot = Join-Path $workspaceRoot ".tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
if (-not (Test-Path $godot)) {
    $godotCommand = Get-Command godot -ErrorAction SilentlyContinue
    if ($godotCommand) {
        $godot = $godotCommand.Source
    }
}
if (Test-Path $godot) {
    & $godot --headless --path $projectRoot --editor --quit
    if ($LASTEXITCODE -ne 0) {
        throw "Godot editor headless validation failed."
    }
    $smokeOutput = & $godot --headless --path $projectRoot --quit-after 2 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "Godot runtime smoke validation failed."
    }
    $smokeOutput | Select-String "07_glacier smoke" | ForEach-Object { $_.Line }
    Write-Output "Godot headless validation: PASS"
} else {
    Write-Output "Godot executable not found; static validation completed."
}

Write-Output ("07_glacier validation: PASS | tiles=4 | height_bytes_each={0} | handoff_files={1}" -f $expectedBytes, $ready.files.Count)
