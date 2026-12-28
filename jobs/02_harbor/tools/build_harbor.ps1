$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$godotCandidates = @(
    (Join-Path $jobRoot "..\..\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"),
    (Join-Path $jobRoot ".tools\godot-4.8\Godot_v4.8-stable_win64_console.exe")
)
$godot = $godotCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
$version = "v0.1.1"
$handoffRoot = Join-Path $jobRoot "handoff\$version"

if (-not (Test-Path -LiteralPath $godot)) {
    throw "Godot executable not found: $godot"
}

& $godot --headless --path $projectRoot --script "res://tools/generate_harbor_data.gd" -- --output "res://generated" --handoff "res://../handoff/$version"
if ($LASTEXITCODE -ne 0) {
    throw "Terrain and edge generation failed."
}

$moduleSource = Join-Path $projectRoot "districts\glass_tide\modules\02_harbor"
$handoffModule = Join-Path $handoffRoot "module"
New-Item -ItemType Directory -Force -Path $handoffModule | Out-Null
Copy-Item -LiteralPath (Join-Path $moduleSource "module.tscn") -Destination $handoffModule -Force
Copy-Item -LiteralPath (Join-Path $moduleSource "harbor_module.gd") -Destination $handoffModule -Force
Copy-Item -LiteralPath (Join-Path $moduleSource "terrain_profile.gd") -Destination $handoffModule -Force
Copy-Item -LiteralPath (Join-Path $moduleSource "pads.json") -Destination $handoffModule -Force
Copy-Item -LiteralPath (Join-Path $moduleSource "route.json") -Destination $handoffModule -Force
Copy-Item -LiteralPath (Join-Path $moduleSource "waterways.json") -Destination $handoffModule -Force
Copy-Item -LiteralPath (Join-Path $projectRoot "demo.gd") -Destination (Join-Path $handoffRoot "demo_reference.gd") -Force
Copy-Item -LiteralPath (Join-Path $jobRoot "README.md") -Destination (Join-Path $handoffRoot "README.md") -Force
Copy-Item -LiteralPath (Join-Path $jobRoot "tools\validate_harbor.ps1") -Destination (Join-Path $handoffRoot "validate_harbor.ps1") -Force
$handoffTiles = Join-Path $handoffRoot "tiles"
New-Item -ItemType Directory -Force -Path $handoffTiles | Out-Null
Get-ChildItem -LiteralPath (Join-Path $projectRoot "generated\tiles") -Directory | ForEach-Object {
    $destination = Join-Path $handoffTiles $_.Name
    New-Item -ItemType Directory -Force -Path $destination | Out-Null
    Copy-Item -LiteralPath (Join-Path $_.FullName "height_mm.i32") -Destination $destination -Force
    Copy-Item -LiteralPath (Join-Path $_.FullName "edges.json") -Destination $destination -Force
}
Copy-Item -LiteralPath (Join-Path $projectRoot "generated\tiles\index.json") -Destination $handoffTiles -Force

& $godot --headless --path $projectRoot --script "res://tools/verify_harbor.gd" -- --handoff "res://../handoff/$version" --report "res://../handoff/$version/validation_report.json"
if ($LASTEXITCODE -ne 0) {
    throw "Harbor verification failed."
}

$files = Get-ChildItem -LiteralPath $handoffRoot -File -Recurse | Where-Object { $_.Name -ne "ready.json" } | Sort-Object FullName
$fileEntries = @()
foreach ($file in $files) {
    $relative = $file.FullName.Substring($handoffRoot.Length + 1).Replace("\", "/")
    $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $fileEntries += [ordered]@{
        path = $relative
        bytes = $file.Length
        sha256 = $hash
    }
}
$reportPath = Join-Path $handoffRoot "validation_report.json"
$report = Get-Content -LiteralPath $reportPath -Raw -Encoding UTF8 | ConvertFrom-Json
$ready = [ordered]@{
    contract = "GT-1.1"
    owner = "02_harbor"
    version = $version.TrimStart("v")
    files = $fileEntries
    tests = @(
        "validate_harbor.ps1",
        "Godot headless editor import",
        "verify_harbor.gd"
    )
    pending = @(
        "Connect the four cross-region gates after adjacent regions submit measured seabeds.",
        "Apply building footprints from group 03 to H01-H06 thresholds.",
        "Apply the world transform Vector3(28672,-0.15,8192) once during global integration."
    )
}
$ready | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $handoffRoot "ready.json") -Encoding UTF8
Write-Output "Handoff complete: $handoffRoot"
