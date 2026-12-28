param([string]$GodotPath)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root "project"
$module = Join-Path $project "districts\glass_tide\modules\04_rooms"
$dataPath = Join-Path $module "rooms.json"
$scriptPath = Join-Path $module "room_module.gd"

$required = @(
    "project\project.godot",
    "project\districts\glass_tide\modules\04_rooms\module.tscn",
    "project\districts\glass_tide\modules\04_rooms\room_module.gd",
    "project\districts\glass_tide\modules\04_rooms\rooms.json",
    "project\demo\demo.tscn",
    "project\demo\demo.gd",
    "project\demo\room_smoke.gd",
    "tests\room_checklist.md",
    "docs\README.md"
)

$missing = @()
foreach ($relative in $required) {
    if (-not (Test-Path (Join-Path $root $relative))) {
        $missing += $relative
    }
}
if ($missing.Count -gt 0) {
    throw ("Missing files: " + ($missing -join ", "))
}

$data = Get-Content -LiteralPath $dataPath -Raw -Encoding utf8 | ConvertFrom-Json
$rooms = @($data.rooms)
if ($rooms.Count -ne 20) {
    throw "Room count is not 20: $($rooms.Count)"
}

$ids = @($rooms | ForEach-Object { $_.id })
if (($ids | Sort-Object -Unique).Count -ne 20) {
    throw "Room IDs are not unique"
}
if (($ids -contains "H01") -eq $false -or ($ids -contains "H20") -eq $false) {
    throw "H01 or H20 is missing"
}

$seenThemes = @($rooms | ForEach-Object { $_.theme } | Sort-Object -Unique)
if ($seenThemes.Count -lt 20) {
    throw "Unique themes are fewer than 20: $($seenThemes.Count)"
}

$streets = Join-Path $root "..\03_streets\project\districts\glass_tide\modules\03_streets"
$shellPath = Join-Path $streets "shells.json"
if (Test-Path -LiteralPath $shellPath) {
    $catalog = Get-Content -LiteralPath $shellPath -Raw -Encoding utf8 | ConvertFrom-Json
    $buildings = (Get-Content -LiteralPath (Join-Path $streets "buildings.json") -Raw -Encoding utf8 | ConvertFrom-Json).buildings
    if ($catalog.version -ne 2 -or $catalog.door_defaults.hinge_side -ne $data.hinge_side) {
        throw "Check 03_streets door convention"
    }
}
foreach ($room in $rooms) {
    if ($catalog) {
        $shell = $catalog.shells | Where-Object { $_.building_id -eq $room.id }
        $building = $buildings | Where-Object { $_.id -eq $room.id }
        $side = if ($room.window_side -eq "right") { 1 } else { -1 }
        $actual = @($room.threshold[0],$room.floor_y,$room.threshold[1],$room.size[0],$room.size[1],$room.door_width,$room.door_height,$side,$room.window_center_z,$room.window_width,$room.window_height,$room.height)
        $height = if ($shell.room_bounds_local) { $shell.room_bounds_local.eave_y[1] } else { $shell.second_floor_slab_y-0.4 }
        $expected = @($shell.threshold_world[0],$shell.base_floor_y,$shell.threshold_world[2],$building.width,$building.depth,$shell.door_clear_width_m,$shell.door_clear_height_m,$shell.window[0],$shell.window[1],$shell.window[2],$shell.window[3],$height)
        for ($i=0; $i -lt $expected.Count; $i++) {
            if ([math]::Abs([double]$actual[$i]-[double]$expected[$i]) -gt 0.0001) { throw "03 mismatch $($room.id) field $i" }
        }
        if ($building.yaw -ne 0 -or !$building.entrance -or $shell.threshold_world[1] -ne $room.floor_y -or $building.base_y -ne $room.floor_y -or $building.position[0] -ne $room.threshold[0] -or $building.position[1] -ne $room.threshold[1] -or ($shell.hinge_side -and $shell.hinge_side -ne "left")) {
            throw "Entrance mismatch $($room.id)"
        }
    }
    if ([double]$room.door_width -ne 2.4 -or [double]$room.door_height -ne 3.2) {
        throw "Door size mismatch: $($room.id)"
    }
    if (@($room.facilities).Count -lt 3) {
        throw "Too few facilities: $($room.id)"
    }
    if ([string]::IsNullOrWhiteSpace($room.route) -or [string]::IsNullOrWhiteSpace($room.detail)) {
        throw "Route or unique detail missing: $($room.id)"
    }
}

$script = Get-Content -LiteralPath $scriptPath -Raw -Encoding utf8
foreach ($signature in @(
    "func set_focus",
    "func set_night",
    "func set_low_detail",
    "func floor_height",
    "func blocked",
    "func anchors",
    "func interact_nearest",
    "func set_door_open",
    "func serialize_state",
    "func restore_state"
)) {
    if ($script -notmatch [regex]::Escape($signature)) {
        throw "Module interface missing: $signature"
    }
}

if ($catalog) { Write-Output "03_streets: PASS | thresholds, bounds, windows, hinges=20" }
if (!$GodotPath) {
    $GodotPath = (Get-Command godot -ErrorAction SilentlyContinue).Source
    foreach ($dir in @("..\..\..\..\.tools\godot-4.8","..\..\..\.tools\godot-4.8")) {
        if (!$GodotPath) {
            $GodotPath = (Get-ChildItem -LiteralPath (Join-Path $root $dir) -Filter "*console.exe" -File -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
        }
    }
}
if (!$GodotPath) { throw "Supply -GodotPath" }
foreach ($run in @("demo","smoke")) {
    $params = @("--headless","--path",$project,"--fixed-fps","60")
    if ($run -eq "demo") { $params += @("--quit-after","3") }
    else { $params += @("--quit-after","300","--script","res://demo/room_smoke.gd") }
    $result = & $GodotPath @params 2>&1
    $code = $LASTEXITCODE
    Write-Output $result
    if ($code -ne 0 -or $result -match "ERROR:|FAIL" -or ($run -eq "smoke" -and !($result -match "ROOM_SMOKE PASS"))) { throw "$run failed" }
}

Write-Output ("Room data: PASS | rooms={0} | unique_themes={1}" -f $rooms.Count, $seenThemes.Count)
Write-Output "Module contracts: PASS"
