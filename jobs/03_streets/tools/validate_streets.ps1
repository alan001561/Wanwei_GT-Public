$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$moduleRoot = Join-Path $projectRoot "districts\glass_tide\modules\03_streets"

$required = @(
    "project\project.godot",
    "project\districts\glass_tide\modules\03_streets\module.tscn",
    "project\districts\glass_tide\modules\03_streets\street_module.gd",
    "project\districts\glass_tide\modules\03_streets\buildings.json",
    "project\districts\glass_tide\modules\03_streets\shells.json",
    "project\demo\demo.tscn",
    "project\demo\demo.gd"
)

$missing = @()
foreach ($relative in $required) {
    if (-not (Test-Path (Join-Path $jobRoot $relative))) {
        $missing += $relative
    }
}
if ($missing.Count -gt 0) {
    throw ("Missing files: " + ($missing -join ", "))
}

$catalog = Get-Content -Encoding UTF8 -Raw (Join-Path $moduleRoot "buildings.json") | ConvertFrom-Json
$shells = Get-Content -Encoding UTF8 -Raw (Join-Path $moduleRoot "shells.json") | ConvertFrom-Json
if ($catalog.buildings.Count -ne 60) {
    throw "Building count is not 60."
}
if (($catalog.buildings | Where-Object { $_.entrance -eq $true }).Count -ne 20) {
    throw "Entrance count is not 20."
}
if (@($shells.shells | Where-Object { $_.building_id -eq "H01" }).Count -ne 1) {
    throw "H01 shell contract is missing."
}
if (@($shells.shells | Where-Object { $_.building_id -eq "H02" }).Count -ne 1) {
    throw "H02 shell contract is missing."
}

$godotPath = Join-Path $jobRoot "..\..\..\..\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
if (-not (Test-Path $godotPath)) {
    $godotPath = Join-Path $jobRoot "..\..\..\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
}
if (-not (Test-Path $godotPath)) {
    $godotCommand = Get-Command godot -ErrorAction SilentlyContinue
    if ($godotCommand) {
        $godotPath = $godotCommand.Source
    }
}

if (Test-Path $godotPath) {
    $report = & $godotPath --headless --path $projectRoot --quit-after 120 --script res://demo/validate_streets.gd 2>&1
    $report | Write-Output
    if ($LASTEXITCODE -ne 0 -or -not ($report -match 'Godot headless validation: PASS') -or ($report -match 'ERROR:')) {
        throw "Godot headless validation failed."
    }
} else {
    Write-Output "Godot executable not found; JSON/static validation completed."
}

$script = Get-Item (Join-Path $moduleRoot "street_module.gd")
if ($shells.shells.Count -ne 20) {
    throw "Shell count is not 20."
}

Write-Output ("Static validation: PASS | buildings={0} entrances={1} | module_bytes={2}" -f $catalog.buildings.Count, ($catalog.buildings | Where-Object { $_.entrance -eq $true }).Count, $script.Length)
