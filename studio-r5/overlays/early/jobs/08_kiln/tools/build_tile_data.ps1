$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$moduleRoot = Join-Path $root "project\districts\glass_tide\modules\08_kiln"
$tileRoot = Join-Path $moduleRoot "data\tiles"
$featureX = 10496.0
$featureZ = -10496.0

function Get-HeightMm([double]$x, [double]$z) {
    $radial = [Math]::Sqrt([Math]::Pow($x - $featureX, 2) + [Math]::Pow($z - $featureZ, 2))
    $ridge = [Math]::Sin($x * 0.018) * 1.7 + [Math]::Cos($z * 0.015) * 1.2 + [Math]::Sin(($x + $z) * 0.009) * 0.8
    if ($radial -lt 520.0) {
        $t = $radial / 520.0
        return [int][Math]::Round((10.0 + 50.0 * $t * $t + $ridge) * 1000.0)
    }
    if ($radial -lt 980.0) {
        $t = ($radial - 520.0) / 460.0
        return [int][Math]::Round((60.0 - 8.0 * $t + $ridge) * 1000.0)
    }
    return [int][Math]::Round((52.0 - 0.018 * ($radial - 980.0) + $ridge) * 1000.0)
}

function Get-MaterialState([double]$x, [double]$z) {
    $radial = [Math]::Sqrt([Math]::Pow($x - $featureX, 2) + [Math]::Pow($z - $featureZ, 2))
    if ($radial -lt 150.0) { return 5 }
    if ($radial -lt 230.0) { return 4 }
    if ([Math]::Sin($x * 0.03) + [Math]::Cos($z * 0.02) -gt 0.8) { return 3 }
    return 2
}

function Get-NormalInt16([double]$x, [double]$z, [double]$axisX, [double]$axisZ) {
    $dx0 = Get-HeightMm ($x - 1.0) $z
    $dx1 = Get-HeightMm ($x + 1.0) $z
    $dz0 = Get-HeightMm $x ($z - 1.0)
    $dz1 = Get-HeightMm $x ($z + 1.0)
    $slopeX = ($dx1 - $dx0) / 2000.0
    $slopeZ = ($dz1 - $dz0) / 2000.0
    $nx = -$slopeX
    $ny = 1.0
    $nz = -$slopeZ
    $length = [Math]::Sqrt($nx * $nx + $ny * $ny + $nz * $nz)
    $nx /= $length
    $ny /= $length
    $nz /= $length
    return @(
        [int16][Math]::Round($nx * 32767.0, [MidpointRounding]::ToEven),
        [int16][Math]::Round($ny * 32767.0, [MidpointRounding]::ToEven),
        [int16][Math]::Round($nz * 32767.0, [MidpointRounding]::ToEven)
    )
}

function Write-LittleEndianInt32([System.IO.Stream]$stream, [int]$value) {
    $bytes = [BitConverter]::GetBytes($value)
    $stream.Write($bytes, 0, 4)
}

function Write-LittleEndianInt16([System.IO.Stream]$stream, [int16]$value) {
    $bytes = [BitConverter]::GetBytes($value)
    $stream.Write($bytes, 0, 2)
}

function Get-EdgeData([int]$ix, [int]$iz, [string]$edgeKey, [int]$edgeIndex) {
    $materialStream = New-Object System.IO.MemoryStream
    $normalStream = New-Object System.IO.MemoryStream
    for ($i = 0; $i -le 256; $i++) {
        if ($edgeKey -eq "N") {
            $x = $ix * 256 - 16384 + $i
            $z = $iz * 256 - 16384
        } elseif ($edgeKey -eq "S") {
            $x = $ix * 256 - 16384 + $i
            $z = ($iz + 1) * 256 - 16384
        } elseif ($edgeKey -eq "W") {
            $x = $ix * 256 - 16384
            $z = $iz * 256 - 16384 + $i
        } else {
            $x = ($ix + 1) * 256 - 16384
            $z = $iz * 256 - 16384 + $i
        }
        Write-LittleEndianInt32 $materialStream (Get-MaterialState $x $z)
        $normal = Get-NormalInt16 $x $z 0 0
        foreach ($component in $normal) {
            Write-LittleEndianInt16 $normalStream $component
        }
    }
    $materialBytes = $materialStream.ToArray()
    $normalBytes = $normalStream.ToArray()
    $sha = [Security.Cryptography.SHA256]::Create()
    $materialHash = ([BitConverter]::ToString($sha.ComputeHash($materialBytes))).Replace("-", "").ToLowerInvariant()
    $normalHash = ([BitConverter]::ToString($sha.ComputeHash($normalBytes))).Replace("-", "").ToLowerInvariant()
    $sha.Dispose()
    $materialStream.Dispose()
    $normalStream.Dispose()
    $edgeId = if ($edgeKey -eq "N") { "H{0:D3}_{1:D3}" -f $ix, $iz } elseif ($edgeKey -eq "S") { "H{0:D3}_{1:D3}" -f $ix, ($iz + 1) } elseif ($edgeKey -eq "W") { "V{0:D3}_{1:D3}" -f $ix, $iz } else { "V{0:D3}_{1:D3}" -f ($ix + 1), $iz }
    return [ordered]@{
        edge_id = $edgeId
        order = "ascending"
        material_sha256 = $materialHash
        normal_sha256 = $normalHash
        roads = @()
        waterways = @()
    }
}

foreach ($tile in @(@{ ix = 104; iz = 22 }, @{ ix = 105; iz = 22 }, @{ ix = 104; iz = 23 }, @{ ix = 105; iz = 23 })) {
    $ix = $tile.ix
    $iz = $tile.iz
    $tileDir = Join-Path $tileRoot ("x{0:D3}_z{1:D3}" -f $ix, $iz)
    New-Item -ItemType Directory -Force -Path $tileDir | Out-Null
    $heightPath = Join-Path $tileDir "height_mm.i32"
    $stream = [System.IO.File]::Open($heightPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
    for ($row = 0; $row -le 256; $row++) {
        for ($column = 0; $column -le 256; $column++) {
            $x = $ix * 256 - 16384 + $column
            $z = $iz * 256 - 16384 + $row
            Write-LittleEndianInt32 $stream (Get-HeightMm $x $z)
        }
    }
    $stream.Dispose()
    $edges = [ordered]@{
        version = 1
        tile_id = "x{0:D3}_z{1:D3}" -f $ix, $iz
        has_ground = $true
        origin_xz_m = @([int]($ix * 256 - 16384), [int]($iz * 256 - 16384))
        edges = [ordered]@{
            N = Get-EdgeData $ix $iz "N" 0
            E = Get-EdgeData $ix $iz "E" 0
            S = Get-EdgeData $ix $iz "S" 0
            W = Get-EdgeData $ix $iz "W" 0
        }
    }
    $edges | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $tileDir "edges.json") -Encoding utf8
}

$index = [ordered]@{
    version = 1
    tile_size_m = 256
    actual_tiles = @("x104_z022", "x105_z022", "x104_z023", "x105_z023")
    ocean_reserved = $true
    unmade_tiles = "pure ocean is indexed by the host and has no terrain file"
}
$index | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $tileRoot "index.json") -Encoding utf8
Write-Output "tile data generated: 4 tiles, 257x257 int32 little-endian heights"
