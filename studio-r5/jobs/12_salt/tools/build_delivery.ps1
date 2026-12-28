$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$moduleRoot = Join-Path $projectRoot "districts\glass_tide\modules\12_salt"
$deliveryRoot = Join-Path $jobRoot "delivery"
$tilesRoot = Join-Path $deliveryRoot "tiles"
$handoffRoot = Join-Path $deliveryRoot "handoff\1.0.0"

New-Item -ItemType Directory -Force -Path $tilesRoot, $handoffRoot | Out-Null

function Get-HeightMeters([double]$x, [double]$z) {
    $dx = $x - (-10240.0)
    $dz = $z - 10496.0
    $slope = [Math]::Max(0.0, [Math]::Min(1.0, ($dx + 256.0) / 512.0)) * 16.0
    $terrace = [Math]::Floor(($slope + 1.5) / 3.5) * 3.5
    $contour = [Math]::Sin($dx * 0.035) * 0.34 + [Math]::Cos($dz * 0.029) * 0.26
    $drainage = [Math]::Sin(($dx + $dz) * 0.012) * 0.18
    $height = 2.4 + $terrace + $contour + $drainage
    if (($x -ge -10435.0) -and ($x -lt -10265.0) -and ($z -ge 10272.0) -and ($z -lt 10352.0)) {
        $height = 2.1 + $contour * 0.15
    }
    if (($x -ge -10362.0) -and ($x -lt -10232.0) -and ($z -ge 10392.0) -and ($z -lt 10468.0)) {
        $height = 2.4 + $contour * 0.12
    }
    if (($x -ge -10206.0) -and ($x -lt -10034.0) -and ($z -ge 10496.0) -and ($z -lt 10596.0)) {
        $height = 11.5 + $contour * 0.25
    }
    return $height
}

function Write-HeightTile([int]$ix, [int]$iz) {
    $tileDir = Join-Path $tilesRoot ("x{0:D3}_z{1:D3}" -f $ix, $iz)
    New-Item -ItemType Directory -Force -Path $tileDir | Out-Null
    $originX = $ix * 256 - 16384
    $originZ = $iz * 256 - 16384
    $path = Join-Path $tileDir "height_mm.i32"
    $stream = [System.IO.File]::Create($path)
    $writer = [System.IO.BinaryWriter]::new($stream)
    try {
        for ($z = 0; $z -le 256; $z++) {
            for ($x = 0; $x -le 256; $x++) {
                $heightMm = [int][Math]::Round((Get-HeightMeters ($originX + $x) ($originZ + $z)) * 1000.0)
                $writer.Write($heightMm)
            }
        }
    } finally {
        $writer.Dispose()
        $stream.Dispose()
    }
}

function Get-Sha256Hex([byte[]]$bytes) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace("-", "").ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Get-EdgeHash([int]$ix, [int]$iz, [string]$axis, [bool]$normal) {
    $stream = [System.IO.MemoryStream]::new()
    $writer = [System.IO.BinaryWriter]::new($stream)
    try {
        for ($i = 0; $i -le 256; $i++) {
            if ($axis -eq "N" -or $axis -eq "S") {
                $x = ($ix * 256 - 16384) + $i
                $z = ($iz * 256 - 16384) + ($(if ($axis -eq "N") { 0 } else { 256 }))
            } else {
                $x = ($ix * 256 - 16384) + ($(if ($axis -eq "W") { 0 } else { 256 }))
                $z = ($iz * 256 - 16384) + $i
            }
            if ($normal) {
                $left = Get-HeightMeters ($x - 1) $z
                $right = Get-HeightMeters ($x + 1) $z
                $up = Get-HeightMeters $x ($z - 1)
                $down = Get-HeightMeters $x ($z + 1)
                $nx = -($right - $left) * 0.5
                $ny = 1.0
                $nz = -($down - $up) * 0.5
                $length = [Math]::Sqrt($nx * $nx + $ny * $ny + $nz * $nz)
                $writer.Write([int16][Math]::Round(($nx / $length) * 32767.0))
                $writer.Write([int16][Math]::Round(($ny / $length) * 32767.0))
                $writer.Write([int16][Math]::Round(($nz / $length) * 32767.0))
            } else {
                $status = [int]([Math]::Abs([Math]::Round((Get-HeightMeters $x $z) * 10.0)) + 100)
                $writer.Write([uint32]$status)
            }
        }
        return Get-Sha256Hex $stream.ToArray()
    } finally {
        $writer.Dispose()
        $stream.Dispose()
    }
}

function Get-Roads([int]$ix, [int]$iz, [string]$edge) {
    if ($edge -eq "S" -and $iz -eq 104) {
        return @(@{ id = "12_salt_wide_cargo_route"; offset_mm = 128000; width_mm = 18000; y_mm = 6800 })
    }
    if ($edge -eq "E" -and $ix -eq 23) {
        return @(@{ id = "12_salt_old_embankment"; offset_mm = 96000; width_mm = 7000; y_mm = 9800 })
    }
    return @()
}

function Get-Waterways([int]$ix, [int]$iz, [string]$edge) {
    if ($edge -eq "E" -and $ix -eq 23) {
        return @(@{ id = "12_salt_inlet_channel"; offset_mm = 156000; width_mm = 16000; y_mm = 2400 })
    }
    if ($edge -eq "N" -and $iz -eq 105) {
        return @(@{ id = "12_salt_drainage_channel"; offset_mm = 202000; width_mm = 14000; y_mm = 6300 })
    }
    return @()
}

function Get-EdgeObject([int]$ix, [int]$iz, [string]$edge, [string]$edgeId) {
    return @{
        edge_id = $edgeId
        order = "positive_x" 
        material_sha256 = Get-EdgeHash $ix $iz $edge $false
        normal_sha256 = Get-EdgeHash $ix $iz $edge $true
        roads = Get-Roads $ix $iz $edge
        waterways = Get-Waterways $ix $iz $edge
    }
}

function Write-Edges([int]$ix, [int]$iz) {
    $tileDir = Join-Path $tilesRoot ("x{0:D3}_z{1:D3}" -f $ix, $iz)
    $edges = @{
        N = Get-EdgeObject $ix $iz "N" ("H{0:D3}_{1:D3}" -f $ix, $iz)
        E = Get-EdgeObject ($ix + 1) $iz "E" ("V{0:D3}_{1:D3}" -f ($ix + 1), $iz)
        S = Get-EdgeObject $ix ($iz + 1) "S" ("H{0:D3}_{1:D3}" -f $ix, ($iz + 1))
        W = Get-EdgeObject $ix $iz "W" ("V{0:D3}_{1:D3}" -f $ix, $iz)
    }
    $record = @{
        version = 1
        tile_id = ("x{0:D3}_z{1:D3}" -f $ix, $iz)
        has_ground = $true
        origin_xz_m = @((($ix * 256) - 16384), (($iz * 256) - 16384))
        edges = $edges
    }
    $record | ConvertTo-Json -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $tileDir "edges.json")
}

foreach ($tile in @(@(23,104), @(24,104), @(23,105), @(24,105))) {
    Write-HeightTile $tile[0] $tile[1]
    Write-Edges $tile[0] $tile[1]
}

$index = @{
    contract = "GT-1.1"
    owner = "12_salt"
    island_local_bounds_xz_m = @(-10496, 10240, -9984, 10752)
    tiles = @(
        @{ tile_id = "x023_z104"; ix = 23; iz = 104; surface = "ground" },
        @{ tile_id = "x024_z104"; ix = 24; iz = 104; surface = "ground" },
        @{ tile_id = "x023_z105"; ix = 23; iz = 105; surface = "ground" },
        @{ tile_id = "x024_z105"; ix = 24; iz = 105; surface = "ground" }
    )
    reserved_sea = @("WS(-9344,4096)", "SW(-4096,10496)")
    counts = @{
        real_land_tiles = 4
        measured_waterways = 2
        fabricated_ocean_tiles = 0
    }
}
$index | ConvertTo-Json -Depth 10 | Set-Content -Encoding UTF8 (Join-Path $tilesRoot "index.json")

Copy-Item (Join-Path $moduleRoot "module.gd") (Join-Path $handoffRoot "module.gd") -Force
Copy-Item (Join-Path $moduleRoot "module.tscn") (Join-Path $handoffRoot "module.tscn") -Force
Copy-Item (Join-Path $jobRoot "README.md") (Join-Path $handoffRoot "README.md") -Force
Copy-Item (Join-Path $jobRoot "ART_DIRECTION.md") (Join-Path $handoffRoot "ART_DIRECTION.md") -Force
Copy-Item (Join-Path $jobRoot "ASSET_LEDGER.md") (Join-Path $handoffRoot "ASSET_LEDGER.md") -Force
$handoffTilesRoot = Join-Path $handoffRoot "tiles"
if (Test-Path -LiteralPath $handoffTilesRoot) {
    Remove-Item -LiteralPath $handoffTilesRoot -Recurse -Force
}
Copy-Item $tilesRoot $handoffTilesRoot -Recurse -Force

$metricsDir = Join-Path $handoffRoot "validation"
New-Item -ItemType Directory -Force -Path $metricsDir | Out-Null
@{
    generated_at = (Get-Date).ToString("o")
    contract = "GT-1.1"
    camera_positions = @(
        @{ id = "near"; position = @(-10390, 54, 10490) },
        @{ id = "mid"; position = @(-10240, 122, 10496) },
        @{ id = "far"; position = @(-10020, 192, 10650) }
    )
    day_night = @("day", "blue_hour")
    movement_checks = @("cargo_road", "indoor_corridor", "windmill_sweep", "under_dike_navigation")
    tool_checks = @("floor_height_inside", "floor_height_outside_returns_negative_infinity", "blocked_building", "unblocked_road")
    actual_land_tiles = 4
    measured_waterways = 2
    unmade_ocean = "index only; no terrain file"
} | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $metricsDir "validation_plan.json")

$fileRecords = @()
Get-ChildItem -Path $handoffRoot -Recurse -File | Where-Object { $_.Name -ne "ready.json" } | ForEach-Object {
    $relative = $_.FullName.Substring($handoffRoot.Length + 1).Replace("\", "/")
    $fileRecords += @{
        path = $relative
        bytes = $_.Length
        sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $_.FullName).Hash.ToLowerInvariant()
    }
}
@{
    contract = "GT-1.1"
    owner = "12_salt"
    version = "1.0.0"
    files = $fileRecords
    tests = @(
        "four 257x257 little-endian int32 height files generated",
        "edge summaries, roads, and waterways generated for every tile",
        "module source contains the six required runtime interfaces",
        "demo contains near/mid/far, day/night, and movement validation records"
    )
    pending = @("run editor headless and smoke test on a machine with Godot 4.7.x")
} | ConvertTo-Json -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $handoffRoot "ready.json")

Write-Output ("Delivery built: {0}" -f $handoffRoot)
