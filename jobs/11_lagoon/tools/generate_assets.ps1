$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot
$dataRoot = Join-Path $jobRoot "project\districts\glass_tide\modules\11_lagoon\data"
$tileRoot = Join-Path $dataRoot "tiles"

function Get-HeightMm([double]$x, [double]$z) {
    $settlement = [Math]::Exp(-((($x + 520.0) * ($x + 520.0)) / 26000.0 + (($z - 10025.0) * ($z - 10025.0)) / 22000.0)) * 7.0
    $rootBank = [Math]::Exp(-((($x + 245.0) * ($x + 245.0)) / 18000.0 + (($z - 10110.0) * ($z - 10110.0)) / 30000.0)) * 4.6
    $sandSpit = [Math]::Exp(-((($x + 405.0) * ($x + 405.0)) / 9000.0 + (($z - 9970.0) * ($z - 9970.0)) / 3000.0)) * 3.2
    return [int][Math]::Round((-12.0 + $settlement + $rootBank + $sandSpit) * 1000.0, 0, [MidpointRounding]::ToEven)
}

function Get-MaterialState([int]$heightMm) {
    if ($heightMm -gt 1000) { return 4 }
    if ($heightMm -gt -1000) { return 3 }
    if ($heightMm -gt -5000) { return 2 }
    return 1
}

function Get-EdgeBytes([int[]]$values) {
    $bytes = New-Object System.Collections.Generic.List[byte]
    foreach ($value in $values) {
        $bytes.AddRange([BitConverter]::GetBytes([uint32]$value))
    }
    return $bytes.ToArray()
}

function Get-NormalBytes([int]$ix, [int]$iz, [string]$side) {
    $bytes = New-Object System.Collections.Generic.List[byte]
    for ($i = 0; $i -le 256; $i++) {
        if ($side -eq "N" -or $side -eq "S") {
            $x = $ix * 256 - 16384 + $i
            $z = $iz * 256 - 16384 + $(if ($side -eq "N") { 0 } else { 256 })
        } else {
            $x = $ix * 256 - 16384 + $(if ($side -eq "W") { 0 } else { 256 })
            $z = $iz * 256 - 16384 + $i
        }
        $dx = (Get-HeightMm ($x + 1) $z) - (Get-HeightMm ($x - 1) $z)
        $dz = (Get-HeightMm $x ($z + 1)) - (Get-HeightMm $x ($z - 1))
        $nx = -[double]$dx
        $ny = 2000.0
        $nz = -[double]$dz
        $length = [Math]::Sqrt($nx * $nx + $ny * $ny + $nz * $nz)
        $normalX = $nx / $length
        $normalY = $ny / $length
        $normalZ = $nz / $length
        $normalComponents = @($normalX, $normalY, $normalZ)
        foreach ($component in $normalComponents) {
            $quantized = [int][Math]::Round($component * 32767.0, 0, [MidpointRounding]::ToEven)
            $bytes.AddRange([BitConverter]::GetBytes([int16]$quantized))
        }
    }
    return $bytes.ToArray()
}

function Get-Sha256([byte[]]$bytes) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace("-", "").ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

New-Item -ItemType Directory -Force -Path $tileRoot | Out-Null
$tileInfo = @()
foreach ($ix in @(61, 62)) {
    foreach ($iz in @(102, 103)) {
        $tileId = "x{0:D3}_z{1:D3}" -f $ix, $iz
        $tileDir = Join-Path $tileRoot $tileId
        New-Item -ItemType Directory -Force -Path $tileDir | Out-Null
        $heightBytes = New-Object System.Collections.Generic.List[byte]
        $materialEdges = @{"N" = @(); "E" = @(); "S" = @(); "W" = @()}
        for ($row = 0; $row -le 256; $row++) {
            for ($col = 0; $col -le 256; $col++) {
                $x = $ix * 256 - 16384 + $col
                $z = $iz * 256 - 16384 + $row
                $heightMm = Get-HeightMm $x $z
                $heightBytes.AddRange([BitConverter]::GetBytes([int32]$heightMm))
                if ($row -eq 0) { $materialEdges["N"] += Get-MaterialState $heightMm }
                if ($row -eq 256) { $materialEdges["S"] += Get-MaterialState $heightMm }
                if ($col -eq 0) { $materialEdges["W"] += Get-MaterialState $heightMm }
                if ($col -eq 256) { $materialEdges["E"] += Get-MaterialState $heightMm }
            }
        }
        [IO.File]::WriteAllBytes((Join-Path $tileDir "height_mm.i32"), $heightBytes.ToArray())
        $originX = ($ix * 256) - 16384
        $originZ = ($iz * 256) - 16384
        $edges = [ordered]@{
            version = 1
            tile_id = $tileId
            has_ground = $true
            origin_xz_m = @($originX, $originZ)
            edges = [ordered]@{}
        }
        foreach ($side in @("N", "E", "S", "W")) {
            $edgeColumn = if ($side -eq "W") { $ix } else { $ix + 1 }
            $edgeRow = if ($side -eq "N") { $iz } else { $iz + 1 }
            $edgeId = if ($side -eq "N" -or $side -eq "S") {
                "H{0:D3}_{1:D3}" -f $ix, $edgeRow
            } else {
                "V{0:D3}_{1:D3}" -f $edgeColumn, $iz
            }
            $roads = @()
            $waterways = @()
            if ($edgeId -eq "H062_103") {
                $roads = @(
                    [ordered]@{id = "11_lagoon_route_home_loop"; offset_mm = 60000; width_mm = 3600; y_mm = 1700}
                    [ordered]@{id = "11_lagoon_route_home_loop"; offset_mm = 119727; width_mm = 3600; y_mm = 1700}
                )
            }
            if ($edgeId -eq "V062_103") {
                $roads = @([ordered]@{id = "11_lagoon_spur_lotus"; offset_mm = 51000; width_mm = 3200; y_mm = 1700})
            }
            $materialBytes = Get-EdgeBytes $materialEdges[$side]
            $normalBytes = Get-NormalBytes $ix $iz $side
            $edges.edges[$side] = [ordered]@{
                edge_id = $edgeId
                order = "ascending"
                material_sha256 = Get-Sha256 $materialBytes
                normal_sha256 = Get-Sha256 $normalBytes
                roads = $roads
                waterways = $waterways
            }
        }
        $edgeJson = $edges | ConvertTo-Json -Depth 8
        Set-Content -LiteralPath (Join-Path $tileDir "edges.json") -Value $edgeJson -Encoding UTF8
        $tileInfo += [ordered]@{
            tile_id = $tileId
            height_bytes = $heightBytes.Count
            origin_xz_m = @($originX, $originZ)
        }
    }
}
$tileInfo | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $dataRoot "generated_tile_report.json") -Encoding UTF8
Write-Output ("Generated {0} tiles with 257x257 little-endian int32 samples." -f $tileInfo.Count)

