$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
Set-Location $jobRoot

$required = @(
    "README.md",
    "contract.json",
    "project/project.godot",
    "project/districts/glass_tide/modules/14_skyline/module.tscn",
    "project/districts/glass_tide/modules/14_skyline/module.gd",
    "project/districts/glass_tide/modules/14_skyline/data/weather_profiles.json",
    "project/districts/glass_tide/modules/14_skyline/data/proxy_manifest.json",
    "project/districts/glass_tide/modules/14_skyline/data/anchors.json",
    "project/demo/demo.tscn",
    "project/demo/demo.gd",
    "project/tools/proxy_bake.gd",
    "project/tools/benchmark.gd",
    "tools/verify_skyline.ps1"
)

$missing = @()
foreach ($file in $required) {
    if (-not (Test-Path -LiteralPath $file)) {
        $missing += $file
    }
}
if ($missing.Count -gt 0) {
    throw ("Missing files: " + ($missing -join ", "))
}

$forbidden = rg -n -i "placeholder|todo|fixme|default material|chromatic_aberration|volumetric_fog" `
    --glob "!README.md" --glob "!contract.json" --glob "!tools/validate.ps1" --glob "!tools/verify_skyline.ps1" `
    $jobRoot 2>$null
if ($LASTEXITCODE -eq 0 -and $forbidden) {
    $allowed = $forbidden | Where-Object { $_ -match "module.gd.*(volumetric_fog|chromatic_aberration)" -or $_ -match "contract.json.*(volumetric_fog|chromatic_aberration)" }
    $unexpected = $forbidden | Where-Object { $allowed -notcontains $_ }
    if ($unexpected) {
        throw ("Forbidden text found:`n" + ($unexpected -join "`n"))
    }
}

$gdFiles = Get-ChildItem -LiteralPath $jobRoot -Recurse -Filter *.gd
foreach ($file in $gdFiles) {
    if ($file.Length -lt 200) {
        throw ("Script too short: " + $file.FullName)
    }
}

$jsonFiles = Get-ChildItem -LiteralPath $jobRoot -Recurse -Filter *.json
foreach ($file in $jsonFiles) {
    Get-Content -Raw -LiteralPath $file.FullName | ConvertFrom-Json | Out-Null
}

$godot = Get-Command godot -ErrorAction SilentlyContinue
if (-not $godot) {
    $sharedRoot = Split-Path (Split-Path (Split-Path $jobRoot -Parent) -Parent) -Parent
    $localGodot = Get-ChildItem -LiteralPath (Join-Path $sharedRoot ".tools") -Filter "Godot_v4.8-stable_win64_console.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($localGodot) {
        $godot = $localGodot
    }
}
if ($godot) {
    $godotPath = if ($godot -is [System.Array]) { $godot[0].FullName } elseif ($godot.Source) { $godot.Source } else { $godot.FullName }
    & $godotPath --headless --path $projectRoot --editor --quit
    if ($LASTEXITCODE -ne 0) {
        throw "Godot editor headless validation failed."
    }
    Write-Output "Godot headless validation: PASS"
} else {
    Write-Output "Godot executable not found; static validation completed."
}

Write-Output ("Static validation: PASS | scripts={0} json={1}" -f $gdFiles.Count, $jsonFiles.Count)
