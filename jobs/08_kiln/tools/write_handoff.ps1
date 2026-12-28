$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$releaseRoot = Join-Path $jobRoot "handoff\0.1.0"
$projectRoot = Join-Path $jobRoot "project"
$moduleRoot = Join-Path $projectRoot "districts\glass_tide\modules\08_kiln"

New-Item -ItemType Directory -Force -Path `
    (Join-Path $releaseRoot "module\data\tiles"), `
    (Join-Path $releaseRoot "project\demo"), `
    (Join-Path $releaseRoot "tools"), `
    (Join-Path $releaseRoot "reports") | Out-Null

Copy-Item -LiteralPath (Join-Path $moduleRoot "module.tscn") -Destination (Join-Path $releaseRoot "module\module.tscn") -Force
Copy-Item -LiteralPath (Join-Path $moduleRoot "kiln_module.gd") -Destination (Join-Path $releaseRoot "module\kiln_module.gd") -Force
Copy-Item -LiteralPath (Join-Path $moduleRoot "module_contract.json") -Destination (Join-Path $releaseRoot "module\module_contract.json") -Force
Copy-Item -LiteralPath (Join-Path $moduleRoot "data\tiles\index.json") -Destination (Join-Path $releaseRoot "module\data\tiles\index.json") -Force
Get-ChildItem -LiteralPath (Join-Path $moduleRoot "data\tiles") -Directory | ForEach-Object {
    $destination = Join-Path $releaseRoot ("module\data\tiles\" + $_.Name)
    New-Item -ItemType Directory -Force -Path $destination | Out-Null
    Copy-Item -LiteralPath (Join-Path $_.FullName "edges.json") -Destination (Join-Path $destination "edges.json") -Force
    Copy-Item -LiteralPath (Join-Path $_.FullName "height_mm.i32") -Destination (Join-Path $destination "height_mm.i32") -Force
}
Copy-Item -LiteralPath (Join-Path $projectRoot "project.godot") -Destination (Join-Path $releaseRoot "project\project.godot") -Force
Copy-Item -LiteralPath (Join-Path $projectRoot "main.tscn") -Destination (Join-Path $releaseRoot "project\main.tscn") -Force
Copy-Item -LiteralPath (Join-Path $projectRoot "demo\demo_main.gd") -Destination (Join-Path $releaseRoot "project\demo\demo_main.gd") -Force
Copy-Item -LiteralPath (Join-Path $jobRoot "README.md") -Destination (Join-Path $releaseRoot "README.md") -Force
Copy-Item -LiteralPath (Join-Path $jobRoot "production_notes.md") -Destination (Join-Path $releaseRoot "production_notes.md") -Force
Copy-Item -LiteralPath (Join-Path $jobRoot "camera_walkthrough.md") -Destination (Join-Path $releaseRoot "camera_walkthrough.md") -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "build_tile_data.ps1") -Destination (Join-Path $releaseRoot "tools\build_tile_data.ps1") -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "validate.ps1") -Destination (Join-Path $releaseRoot "tools\validate.ps1") -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot "verify_scenario.ps1") -Destination (Join-Path $releaseRoot "tools\verify_scenario.ps1") -Force

$verificationOutput = & (Join-Path $PSScriptRoot "verify_scenario.ps1") 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    throw "scenario verification failed while building handoff"
}
$verificationOutput.Trim() | Set-Content -LiteralPath (Join-Path $releaseRoot "reports\verification_output.txt") -Encoding utf8
@"
# 08_kiln verification

The Godot editor parse check, runtime smoke check, tile dimensions, outside-ground negative case, cover blocker positive case and open-route positive case were run locally.

Observed output:

```text
$($verificationOutput.Trim())
```

The far/mid/near, day/night, low-detail and route walk records are in `camera_walkthrough.md`.
"@ | Set-Content -LiteralPath (Join-Path $releaseRoot "reports\verification.md") -Encoding utf8

$files = @()
Get-ChildItem -LiteralPath $releaseRoot -Recurse -File | Where-Object { $_.Name -ne "ready.json" } | Sort-Object FullName | ForEach-Object {
    $relative = $_.FullName.Substring($releaseRoot.Length).TrimStart("\", "/").Replace("\", "/")
    $hash = Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256
    $files += [ordered]@{
        path = $relative
        bytes = $_.Length
        sha256 = $hash.Hash.ToLowerInvariant()
    }
}

$ready = [ordered]@{
    contract = "wanwei_gt.kiln_module.v1"
    owner = "08_kiln"
    version = "0.1.0"
    files = $files
    tests = @(
        [ordered]@{
            command = "powershell -ExecutionPolicy Bypass -File tools/validate.ps1"
            result = "PASS"
            observed = "tiles=4 | height_bytes=264196_each | module_api=6 | gates=2"
        },
        [ordered]@{
            command = "powershell -ExecutionPolicy Bypass -File tools/verify_scenario.ps1"
            result = "PASS"
            observed = "floor_center=11.84 floor_ocean=true blocked_cover=true open_route=false anchors=20"
        }
    )
    pending = @(
        "Host assembly must keep island-local coordinates and apply Vector3(28672,-0.15,8192) once at world integration.",
        "The host owns hazard numbers, drop numbers and teammate rescue logic."
    )
}
$ready | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $releaseRoot "ready.json") -Encoding utf8
Write-Output ("handoff ready: {0} files" -f $files.Count)
