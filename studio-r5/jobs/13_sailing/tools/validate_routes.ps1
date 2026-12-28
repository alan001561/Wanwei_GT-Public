$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$manifestPath = Join-Path $root "project\districts\glass_tide\modules\13_sailing\route_manifest.json"
$manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

function Get-Distance($a, $b) {
    $dx = [double]$b[0] - [double]$a[0]
    $dz = [double]$b[1] - [double]$a[1]
    return [Math]::Sqrt($dx * $dx + $dz * $dz)
}

function Get-PolylineLength($points) {
    $total = 0.0
    for($i = 0; $i -lt $points.Count - 1; $i++) {
        $total += Get-Distance $points[$i] $points[$i + 1]
    }
    return $total
}

if ($manifest.contract -ne "GT-1.1") { throw "contract mismatch" }
if ($manifest.owner -ne "13_sailing") { throw "owner mismatch" }
if ($manifest.gates.Count -ne 13) { throw "expected 13 gates including W0" }
if ($manifest.routes.Count -ne 6) { throw "expected W0 + WC/CN/CE/CS + outer_ring" }

$w0 = $manifest.routes | Where-Object id -eq "W0_arrival"
if (($w0.points[0][0] -ne -16384) -or ($w0.points[0][1] -ne -1024)) { throw "W0 start mismatch" }
if (($w0.points[$w0.points.Count - 1][0] -ne -96) -or ($w0.points[$w0.points.Count - 1][1] -ne 64)) { throw "Dock end mismatch" }

$badGates = @($manifest.gates | Where-Object { [double]$_.width_m -lt 128 -or [double]$_.bed_y -ne -12 })
if ($badGates.Count -gt 0) { throw "gate width/bed contract mismatch" }

Write-Output ("[13_sailing] contract={0} owner={1} gates={2} routes={3}" -f $manifest.contract, $manifest.owner, $manifest.gates.Count, $manifest.routes.Count)
foreach($route in $manifest.routes) {
    $length = Get-PolylineLength $route.points
    Write-Output ("[13_sailing] route={0} points={1} length_m={2:N1} width_m={3:N0} min_depth_m={4:N1} risk={5}" -f $route.id, $route.points.Count, $length, $route.width_m, $route.min_depth_m, $route.risk)
}
Write-Output "[13_sailing] static route validation: PASS"

