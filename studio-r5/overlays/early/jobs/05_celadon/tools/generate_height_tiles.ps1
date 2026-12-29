param(
    [string]$JobRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$tilesRoot = Join-Path $JobRoot 'project\districts\glass_tide\tiles'
New-Item -ItemType Directory -Force -Path $tilesRoot | Out-Null

function Get-HeightMm([double]$x, [double]$z) {
    $dx = $x + 10020.0
    $dz = $z - 48.0
    $distance = [Math]::Sqrt($dx * $dx + $dz * $dz)
    $ridge = [Math]::Max(0.0, [Math]::Min(1.0, 1.0 - $distance / 235.0))
    $height = 1.15 + 2.1 * $ridge
    $height += 0.34 * [Math]::Sin(($x + 10000.0) * 0.045) * [Math]::Cos(($z - 20.0) * 0.036)
    $beachLift = [Math]::Max(0.0, [Math]::Min(1.0, ($x + 10240.0) / 140.0)) * 0.35
    $height = [Math]::Max(0.18, $height + $beachLift)
    return [int][Math]::Round($height * 1000.0)
}

function Get-Normal([double]$x, [double]$z) {
    $step = 1.0
    $left = Get-HeightMm ($x - $step) $z
    $right = Get-HeightMm ($x + $step) $z
    $north = Get-HeightMm $x ($z - $step)
    $south = Get-HeightMm $x ($z + $step)
    $nx = [double]($left - $right)
    $ny = 2000.0
    $nz = [double]($north - $south)
    $length = [Math]::Sqrt($nx * $nx + $ny * $ny + $nz * $nz)
    $normalX = $nx / $length
    $normalY = $ny / $length
    $normalZ = $nz / $length
    return @($normalX, $normalY, $normalZ)
}

function Get-EdgeHash([int]$ix, [int]$iz, [string]$edge, [string]$kind) {
    $bytes = New-Object System.Collections.Generic.List[byte]
    for ($i = 0; $i -lt 257; $i++) {
        if ($edge -eq 'N' -or $edge -eq 'S') {
            $x = -16384.0 + $ix * 256.0 + $i
            $z = -16384.0 + $iz * 256.0 + $(if ($edge -eq 'N') { 0.0 } else { 256.0 })
        } else {
            $x = -16384.0 + $ix * 256.0 + $(if ($edge -eq 'W') { 0.0 } else { 256.0 })
            $z = -16384.0 + $iz * 256.0 + $i
        }
        if ($kind -eq 'material') {
            $state = [uint32][Math]::Max(1, [Math]::Round((Get-HeightMm $x $z) / 250.0))
            $bytes.AddRange([BitConverter]::GetBytes($state))
        } else {
            $normal = Get-Normal $x $z
            foreach ($component in $normal) {
                $quantized = [int][Math]::Round($component * 32767.0)
                $bytes.AddRange([BitConverter]::GetBytes([int16]$quantized))
            }
        }
    }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    return ([BitConverter]::ToString($sha.ComputeHash($bytes.ToArray())) -replace '-', '').ToLowerInvariant()
}

$tileIds = @(
    @{ ix = 23; iz = 63 },
    @{ ix = 24; iz = 63 },
    @{ ix = 23; iz = 64 },
    @{ ix = 24; iz = 64 }
)

foreach ($tile in $tileIds) {
    $ix = [int]$tile.ix
    $iz = [int]$tile.iz
    $tileId = 'x{0:D3}_z{1:D3}' -f $ix, $iz
    $tileDir = Join-Path $tilesRoot $tileId
    New-Item -ItemType Directory -Force -Path $tileDir | Out-Null
    $stream = [System.IO.MemoryStream]::new()
    $writer = [System.IO.BinaryWriter]::new($stream)
    for ($row = 0; $row -lt 257; $row++) {
        for ($col = 0; $col -lt 257; $col++) {
            $x = -16384.0 + $ix * 256.0 + $col
            $z = -16384.0 + $iz * 256.0 + $row
            $writer.Write([int32](Get-HeightMm $x $z))
        }
    }
    $writer.Flush()
    [System.IO.File]::WriteAllBytes((Join-Path $tileDir 'height_mm.i32'), $stream.ToArray())
    $writer.Dispose()
    $stream.Dispose()

    $originX = -16384 + ($ix * 256)
    $originZ = -16384 + ($iz * 256)
    $edges = [ordered]@{
        version = 1
        tile_id = $tileId
        has_ground = $true
        origin_xz_m = @($originX, $originZ)
        edges = [ordered]@{}
    }
    foreach ($edge in @('N', 'E', 'S', 'W')) {
        $edgeId = if ($edge -eq 'N') {
            'H_{0:D3}_{1:D3}' -f $ix, $iz
        } elseif ($edge -eq 'S') {
            'H_{0:D3}_{1:D3}' -f $ix, ($iz + 1)
        } elseif ($edge -eq 'W') {
            'V_{0:D3}_{1:D3}' -f $ix, $iz
        } else {
            'V_{0:D3}_{1:D3}' -f ($ix + 1), $iz
        }
        $edgeOrder = if ($edge -eq 'N' -or $edge -eq 'S') { '+X' } else { '+Z' }
        $edges.edges[$edge] = [ordered]@{
            edge_id = $edgeId
            order = $edgeOrder
            material_sha256 = Get-EdgeHash $ix $iz $edge 'material'
            normal_sha256 = Get-EdgeHash $ix $iz $edge 'normal'
            roads = @()
            waterways = @()
        }
    }
    $edges | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $tileDir 'edges.json')
}

$tileIndex = [ordered]@{
    version = 1
    contract = 'GT-1.1'
    tiles = @(
        [ordered]@{ tile_id = 'x023_z063'; ix = 23; iz = 63; content = 'ground' },
        [ordered]@{ tile_id = 'x024_z063'; ix = 24; iz = 63; content = 'ground' },
        [ordered]@{ tile_id = 'x023_z064'; ix = 23; iz = 64; content = 'ground' },
        [ordered]@{ tile_id = 'x024_z064'; ix = 24; iz = 64; content = 'ground' }
    )
    ocean_policy = 'unmade ocean remains indexed only and has no fabricated height file'
}
$tileIndex | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $tilesRoot 'index.json')
Write-Output "Generated 4 deterministic terrain tiles under $tilesRoot"
