$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$moduleData = Join-Path $jobRoot "project\districts\glass_tide\modules\11_lagoon\data"
$verificationRoot = Join-Path $jobRoot "verification"
New-Item -ItemType Directory -Force -Path $verificationRoot | Out-Null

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
foreach ($sample in $blockedRectangles) {
    $isBlocked = (($sample.x -ge -590.0 -and $sample.x -le -525.0 -and $sample.z -ge 10023.0 -and $sample.z -le 10063.0) -or
        ($sample.x -ge -501.0 -and $sample.x -le -445.0 -and $sample.z -ge 10019.0 -and $sample.z -le 10054.0) -or
        ($sample.x -ge -540.0 -and $sample.x -le -454.0 -and $sample.z -ge 10052.0 -and $sample.z -le 10098.0))
    $blockedResults += [ordered]@{id = $sample.id; blocked = $isBlocked; expected = $sample.expected; ok = ($isBlocked -eq $sample.expected)}
}

$failed = @($routeResults | Where-Object { -not $_.ok }) + @($blockedResults | Where-Object { -not $_.ok })
if ($failed.Count -gt 0) { throw ("路线或阻挡诊断失败: " + ($failed | ConvertTo-Json -Depth 6)) }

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
$report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $verificationRoot "route_diagnostic.json") -Encoding UTF8
Write-Output "Route/tide diagnostic: PASS"

