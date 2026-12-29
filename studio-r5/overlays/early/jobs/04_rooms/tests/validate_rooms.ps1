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

$controlPoints = @{
    H01 = "-16.0,40.0"
    H02 = "44.0,26.0"
    H03 = "84.0,6.0"
    H04 = "136.0,-44.0"
    H05 = "-32.0,116.0"
    H06 = "210.0,-158.0"
}
foreach ($room in $rooms) {
    $point = "$($room.threshold[0]),$($room.threshold[1])"
    if ($controlPoints.ContainsKey($room.id) -and $controlPoints[$room.id] -ne $point) {
        throw "Threshold control point mismatch: $($room.id) -> $point"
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
    "func set_door_open",
    "func serialize_state",
    "func restore_state"
)) {
    if ($script -notmatch [regex]::Escape($signature)) {
        throw "Module interface missing: $signature"
    }
}

$godot = Get-ChildItem -LiteralPath (Join-Path $root "..\..\..\.tools\godot-4.8") -Filter "*console.exe" -File -ErrorAction SilentlyContinue | Select-Object -First 1
if ($null -eq $godot) {
    $godot = Get-Command godot -ErrorAction SilentlyContinue
}

if ($godot) {
    $godotPath = if ($godot -is [System.IO.FileInfo]) { $godot.FullName } else { $godot.Source }
    & $godotPath --headless --path $project --editor --quit
    if ($LASTEXITCODE -ne 0) {
        throw "Godot editor import check failed"
    }
    & $godotPath --headless --path $project --quit-after 3
    if ($LASTEXITCODE -ne 0) {
        throw "Godot runtime smoke check failed"
    }
    & $godotPath --headless --path $project --script res://demo/room_smoke.gd
    if ($LASTEXITCODE -ne 0) {
        throw "Room contract smoke check failed"
    }
    Write-Output "Godot headless editor: PASS"
    Write-Output "Godot headless smoke: PASS"
    Write-Output "Room contract smoke: PASS"
} else {
    Write-Output "Godot executable not found; static checks only."
}

Write-Output ("Room data: PASS | rooms={0} | unique_themes={1}" -f $rooms.Count, $seenThemes.Count)
Write-Output "Module contracts: PASS"
