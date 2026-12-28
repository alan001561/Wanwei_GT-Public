param([switch]$NoWrite)
$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$moduleData = Join-Path $jobRoot "project\districts\glass_tide\modules\11_lagoon\data"
$verificationRoot = Join-Path $jobRoot "verification"
if (-not $NoWrite) { New-Item -ItemType Directory -Force -Path $verificationRoot | Out-Null }

function Get-TerrainHeight([double]$x, [double]$z) {
    $settlement = [Math]::Exp(-((($x + 520.0) * ($x + 520.0)) / 26000.0 + (($z - 10025.0) * ($z - 10025.0)) / 22000.0)) * 7.0
    $rootBank = [Math]::Exp(-((($x + 245.0) * ($x + 245.0)) / 18000.0 + (($z - 10110.0) * ($z - 10110.0)) / 30000.0)) * 4.6
    $sandSpit = [Math]::Exp(-((($x + 405.0) * ($x + 405.0)) / 9000.0 + (($z - 9970.0) * ($z - 9970.0)) / 3000.0)) * 3.2
    return -12.0 + $settlement + $rootBank + $sandSpit
}

$tideStates = Get-Content -LiteralPath (Join-Path $moduleData "tide_states.json") -Raw | ConvertFrom-Json
$routes = Get-Content -LiteralPath (Join-Path $moduleData "routes.json") -Raw | ConvertFrom-Json
$draft = [double]$tideStates.boat_draft_m
$safeDepth = [double]$tideStates.minimum_safe_depth_m
$actorRadius = [double]$tideStates.two_person.actor_radius_m
$shoulderClearance = [double]$tideStates.two_person.shoulder_clearance_m
$requiredWidth = [double]$tideStates.two_person.required_route_width_m

$states = @("ebb", "normal", "flood")
$routeResults = @()
foreach ($stateName in $states) {
    $level = [double]$tideStates.water_level_m.PSObject.Properties[$stateName].Value
    foreach ($route in $routes.routes) {
        $minDepth = [double]::PositiveInfinity
        foreach ($probe in $route.boat_probe_points) {
            $probeX = [double]$probe[0]
            $probeZ = [double]$probe[1]
            $terrain = Get-TerrainHeight $probeX $probeZ
            $depth = $level - $terrain - $draft
            if ($depth -lt $minDepth) { $minDepth = $depth }
        }
        $width = [double]$route.width_m
        $twoPersonOk = $width -ge $requiredWidth
        $depthOk = $minDepth -ge $safeDepth
        $routeResults += [ordered]@{
            tide = $stateName
            route_id = $route.id
            width_m = [Math]::Round($width, 2)
            two_person_required_m = [Math]::Round($requiredWidth, 2)
            two_person_ok = $twoPersonOk
            min_boat_depth_m = [Math]::Round($minDepth, 3)
            safe_depth_m = [Math]::Round($safeDepth, 2)
            boat_depth_ok = $depthOk
            ok = ($twoPersonOk -and $depthOk)
        }
    }
}

$blockedRectangles = @(
    [ordered]@{id = "main_route_positive"; x = -560.0; z = 10040.0; expected = $true},
    [ordered]@{id = "water_edge_negative"; x = -430.0; z = 10000.0; expected = $false}
)
$blockedResults = @()
$layout = Get-Content -LiteralPath (Join-Path $moduleData "layout.json") -Raw | ConvertFrom-Json
foreach ($sample in $blockedRectangles) {
    $isBlocked = $false
    foreach ($entry in $layout.obstacles_xz_width_length_height.PSObject.Properties) {
        $v = $entry.Value
        if ([Math]::Abs($sample.x-$v[0]) -lt $v[2]/2 -and [Math]::Abs($sample.z-$v[1]) -lt $v[3]/2) { $isBlocked = $true }
    }
    $blockedResults += [ordered]@{id = $sample.id; blocked = $isBlocked; expected = $sample.expected; ok = ($isBlocked -eq $sample.expected)}
}

$failed = @($routeResults | Where-Object { -not $_.ok }) + @($blockedResults | Where-Object { -not $_.ok })
if ($failed.Count -gt 0) { throw ("路线或阻挡诊断失败: " + ($failed | ConvertTo-Json -Depth 6)) }

$seenEdges = @{}
$shared = 0
$tiles = Get-Content -LiteralPath (Join-Path $moduleData "tile_index.json") -Raw | ConvertFrom-Json
foreach ($tile in $tiles.tile_bounds) {
    $dir = Join-Path $moduleData $tile.path
    $grid = [IO.File]::ReadAllBytes((Join-Path $dir "height_mm.i32"))
    if ($grid.Length -ne 264196) { throw $tile.tile_id }
    $edges = (Get-Content -LiteralPath (Join-Path $dir "edges.json") -Raw | ConvertFrom-Json).edges
    foreach ($side in "N","E","S","W") {
        $edge = $edges.$side
        $id = $edge.edge_id
        $samples = foreach ($i in 0..256) {
            $index = switch ($side) {
                "N" { $i }
                "E" { 257*$i+256 }
                "S" { 257*256+$i }
                "W" { 257*$i }
            }
            [BitConverter]::ToInt32($grid,4*$index)
        }
        $signature = ($edge | ConvertTo-Json -Depth 6 -Compress) + ($samples -join ",")
        if ($seenEdges.ContainsKey($id)) {
            if ($seenEdges[$id] -cne $signature) { throw "接缝不一致 $id" }
            $shared++
        }
        $seenEdges[$id] = $signature
    }
}
if ($shared -ne 4) { throw "共享边数量错误 $shared" }
Write-Output "Shared edges: $shared x 257 heights + normal/material digests + roads/waterways: PASS"

$report = [ordered]@{
    version = 1
    module = "11_lagoon"
    generated_at = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
    safe_depth_m = $safeDepth
    required_two_person_width_m = $requiredWidth
    tide_routes = $routeResults
    blocked_samples = $blockedResults
    result = "PASS"
}
if (-not $NoWrite) {
    $report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $verificationRoot "route_diagnostic.json") -Encoding UTF8
}
Write-Output ($routeResults.min_boat_depth_m -join ", ")
Write-Output "Route/tide diagnostic: PASS"

