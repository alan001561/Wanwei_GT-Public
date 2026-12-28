param(
    [string]$JobRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$projectRoot = Join-Path $JobRoot 'project'
$moduleRoot = Join-Path $projectRoot 'districts\glass_tide\modules\05_celadon'
$tilesRoot = Join-Path $projectRoot 'districts\glass_tide\tiles'
$failures = New-Object System.Collections.Generic.List[string]

function Require-File([string]$relativePath) {
    $path = Join-Path $JobRoot $relativePath
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        $failures.Add("missing: $relativePath")
    }
}

foreach ($required in @(
    'README.md',
    'DESIGN_CONTRACT.md',
    'project\project.godot',
    'project\demo\main.tscn',
    'project\demo\demo.gd',
    'project\demo\player_controller.gd',
    'project\districts\glass_tide\modules\05_celadon\module.tscn',
    'project\districts\glass_tide\modules\05_celadon\module.gd',
    'project\districts\glass_tide\modules\05_celadon\route.json',
    'project\districts\glass_tide\modules\05_celadon\anchors.json',
    'project\districts\glass_tide\tiles\index.json'
)) {
    Require-File $required
}

$moduleScript = Get-Content -Raw (Join-Path $moduleRoot 'module.gd')
$readmeText = Get-Content -Raw (Join-Path $JobRoot 'README.md')
foreach ($requiredFunction in @('set_focus', 'set_night', 'set_low_detail', 'floor_height', 'blocked', 'anchors')) {
    if ($moduleScript -notmatch "func\s+$requiredFunction\s*\(") {
        $failures.Add("missing interface: $requiredFunction")
    }
}
foreach ($forbidden in @('TODO', 'placeholder', 'PLACEHOLDER', 'TEMP_BLOCK')) {
    if ($moduleScript.Contains($forbidden) -or $readmeText.Contains($forbidden)) {
        $failures.Add("forbidden placeholder word: $forbidden")
    }
}

try {
    $route = Get-Content -Raw (Join-Path $moduleRoot 'route.json') | ConvertFrom-Json
    if ($route.safe_corridor_width_m -lt 48.0) { $failures.Add('route corridor narrower than 48m') }
    if ($route.minimum_depth_m -lt 3.0) { $failures.Add('route depth lower than 3m') }
    if ($route.points.Count -lt 3) { $failures.Add('route has too few points') }
    for ($i = 1; $i -lt $route.points.Count; $i++) {
        $dx = [double]$route.points[$i].x - [double]$route.points[$i - 1].x
        $dz = [double]$route.points[$i].z - [double]$route.points[$i - 1].z
        if ([Math]::Sqrt($dx * $dx + $dz * $dz) -le 0.0) {
            $failures.Add("route duplicate point at index $i")
        }
    }
} catch {
    $failures.Add("route JSON invalid: $($_.Exception.Message)")
}

try {
    $anchors = Get-Content -Raw (Join-Path $moduleRoot 'anchors.json') | ConvertFrom-Json
    foreach ($anchor in $anchors) {
        if (-not $anchor.id.StartsWith('05_celadon')) { $failures.Add("anchor id does not start with 05_celadon: $($anchor.id)") }
        if ($anchor.position.Count -ne 3) { $failures.Add("anchor position malformed: $($anchor.id)") }
    }
} catch {
    $failures.Add("anchors JSON invalid: $($_.Exception.Message)")
}

foreach ($tile in @('x023_z063', 'x024_z063', 'x023_z064', 'x024_z064')) {
    $heightPath = Join-Path (Join-Path $tilesRoot $tile) 'height_mm.i32'
    $edgePath = Join-Path (Join-Path $tilesRoot $tile) 'edges.json'
    if (-not (Test-Path -LiteralPath $heightPath)) {
        $failures.Add("missing height data: $tile")
    } elseif ((Get-Item -LiteralPath $heightPath).Length -ne 264196) {
        $failures.Add("height data length mismatch: $tile")
    }
    if (-not (Test-Path -LiteralPath $edgePath)) {
        $failures.Add("missing edges.json: $tile")
    } else {
        try {
            $edges = Get-Content -Raw $edgePath | ConvertFrom-Json
            if ($edges.version -ne 1 -or $edges.tile_id -ne $tile -or $edges.has_ground -ne $true) {
                $failures.Add("edge header mismatch: $tile")
            }
            foreach ($edgeName in @('N', 'E', 'S', 'W')) {
                if ($null -eq $edges.edges.$edgeName) { $failures.Add("missing edge $edgeName in $tile") }
            }
        } catch {
            $failures.Add("edges JSON invalid: $tile")
        }
    }
}

function Read-Edge([string]$tileId, [string]$edgeName) {
    $path = Join-Path (Join-Path $tilesRoot $tileId) 'edges.json'
    return (Get-Content -Raw $path | ConvertFrom-Json).edges.$edgeName
}

foreach ($pair in @(
    @('x023_z063', 'E', 'x024_z063', 'W'),
    @('x023_z064', 'E', 'x024_z064', 'W'),
    @('x023_z063', 'S', 'x023_z064', 'N'),
    @('x024_z063', 'S', 'x024_z064', 'N')
)) {
    $left = Read-Edge $pair[0] $pair[1]
    $right = Read-Edge $pair[2] $pair[3]
    if ($left.material_sha256 -ne $right.material_sha256 -or $left.normal_sha256 -ne $right.normal_sha256) {
        $failures.Add("shared edge hash mismatch: $($pair[0]).$($pair[1]) <> $($pair[2]).$($pair[3])")
    }
}

if ($failures.Count -gt 0) {
    $failures | ForEach-Object { Write-Error $_ }
    exit 1
}

Write-Output 'PASS: 05_celadon static contract, route, anchors and terrain tile checks'
