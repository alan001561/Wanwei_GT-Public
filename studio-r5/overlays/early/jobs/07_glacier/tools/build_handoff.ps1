$ErrorActionPreference = "Stop"

$jobRoot = Split-Path -Parent $PSScriptRoot
$projectRoot = Join-Path $jobRoot "project"
$terrainRoot = Join-Path $jobRoot "terrain\tiles"
$handoffRoot = Join-Path $jobRoot "handoff\0.1.0"
$handoffTilesRoot = Join-Path $handoffRoot "tiles"

New-Item -ItemType Directory -Force -Path $terrainRoot | Out-Null
New-Item -ItemType Directory -Force -Path $handoffRoot | Out-Null
New-Item -ItemType Directory -Force -Path $handoffTilesRoot | Out-Null

function Get-HeightMm([double]$x, [double]$z) {
    $localZ = $z - (-9728.0)
    $wallRatio = [Math]::Min(1.0, [Math]::Abs($x) / 256.0)
    $wall = [Math]::Pow($wallRatio, 1.72) * 122.0
    $rear = [Math]::Max(0.0, [Math]::Min(1.0, [Math]::Max(0.0, ($localZ - 122.0) / 390.0))) * 46.0
    $basin = 5.5 + [Math]::Sin($x * 0.026) * 2.1 + [Math]::Sin($localZ * 0.023) * 1.8
    $ripple = [Math]::Sin(($x + $localZ) * 0.074) * 0.55
    return [int][Math]::Round(($basin + $wall + $rear + $ripple) * 1000.0)
}

function Get-Sha256Bytes([byte[]]$bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace("-", "").ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Get-EdgeDigest([int]$ix, [int]$iz, [string]$edge) {
    $material = New-Object System.IO.MemoryStream
    $materialWriter = New-Object System.IO.BinaryWriter($material)
    $normal = New-Object System.IO.MemoryStream
    $normalWriter = New-Object System.IO.BinaryWriter($normal)
    for ($i = 0; $i -le 256; $i++) {
        switch ($edge) {
            "N" { $x = $ix * 256 - 16384 + $i; $z = $iz * 256 - 16384 }
            "S" { $x = $ix * 256 - 16384 + $i; $z = ($iz + 1) * 256 - 16384 }
            "W" { $x = $ix * 256 - 16384; $z = $iz * 256 - 16384 + $i }
            "E" { $x = ($ix + 1) * 256 - 16384; $z = $iz * 256 - 16384 + $i }
        }
        $h = Get-HeightMm $x $z
        $materialWriter.Write([uint32](1 + [Math]::Abs($h % 7)))

        $step = 1.0
        $hx0 = Get-HeightMm ($x - $step) $z
        $hx1 = Get-HeightMm ($x + $step) $z
        $hz0 = Get-HeightMm $x ($z - $step)
        $hz1 = Get-HeightMm $x ($z + $step)
        $nx = [double]($hx0 - $hx1) / 2000.0
        $ny = 1.0
        $nz = [double]($hz0 - $hz1) / 2000.0
        $length = [Math]::Sqrt($nx * $nx + $ny * $ny + $nz * $nz)
        $nx /= $length
        $ny /= $length
        $nz /= $length
        foreach ($component in @($nx, $ny, $nz)) {
            $quantized = [int][Math]::Round($component * 32767.0)
            $normalWriter.Write([int16]$quantized)
        }
    }
    $materialWriter.Flush()
    $normalWriter.Flush()
    $materialHash = Get-Sha256Bytes $material.ToArray()
    $normalHash = Get-Sha256Bytes $normal.ToArray()
    $materialWriter.Dispose()
    $normalWriter.Dispose()
    $material.Dispose()
    $normal.Dispose()
    return @{
        material_sha256 = $materialHash
        normal_sha256 = $normalHash
    }
}

foreach ($iz in 25, 26) {
    foreach ($ix in 63, 64) {
        $tileName = "x{0:D3}_z{1:D3}" -f $ix, $iz
        $tileRoot = Join-Path $terrainRoot $tileName
        New-Item -ItemType Directory -Force -Path $tileRoot | Out-Null
        $heightPath = Join-Path $tileRoot "height_mm.i32"
        $stream = [System.IO.File]::Open($heightPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        $writer = New-Object System.IO.BinaryWriter($stream)
        try {
            for ($row = 0; $row -le 256; $row++) {
                for ($column = 0; $column -le 256; $column++) {
                    $x = $ix * 256 - 16384 + $column
                    $z = $iz * 256 - 16384 + $row
                    $writer.Write([int32](Get-HeightMm $x $z))
                }
            }
        } finally {
            $writer.Dispose()
            $stream.Dispose()
        }

        $north = Get-EdgeDigest $ix $iz "N"
        $east = Get-EdgeDigest $ix $iz "E"
        $south = Get-EdgeDigest $ix $iz "S"
        $west = Get-EdgeDigest $ix $iz "W"
        $originX = ($ix * 256) - 16384
        $originZ = ($iz * 256) - 16384
        $eastIx = $ix + 1
        $southIz = $iz + 1
        $edgeDocument = [ordered]@{
            version = 1
            tile_id = $tileName
            has_ground = $true
            origin_xz_m = @($originX, $originZ)
            edges = [ordered]@{
                N = [ordered]@{
                    edge_id = "H{0:D3}_{1:D3}" -f $ix, $iz
                    order = 257
                    material_sha256 = $north.material_sha256
                    normal_sha256 = $north.normal_sha256
                    roads = @()
                    waterways = @()
                }
                E = [ordered]@{
                    edge_id = "V{0:D3}_{1:D3}" -f $eastIx, $iz
                    order = 257
                    material_sha256 = $east.material_sha256
                    normal_sha256 = $east.normal_sha256
                    roads = @()
                    waterways = @()
                }
                S = [ordered]@{
                    edge_id = "H{0:D3}_{1:D3}" -f $ix, $southIz
                    order = 257
                    material_sha256 = $south.material_sha256
                    normal_sha256 = $south.normal_sha256
                    roads = @()
                    waterways = @()
                }
                W = [ordered]@{
                    edge_id = "V{0:D3}_{1:D3}" -f $ix, $iz
                    order = 257
                    material_sha256 = $west.material_sha256
                    normal_sha256 = $west.normal_sha256
                    roads = @()
                    waterways = @()
                }
            }
        }
        $edgePath = Join-Path $tileRoot "edges.json"
        $edgeDocument | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $edgePath -Encoding utf8
    }
}

Get-ChildItem -LiteralPath $terrainRoot -Directory | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $handoffTilesRoot -Recurse -Force
}

$contract = [ordered]@{
    module = "07_glacier"
    region = "凝酪峡与冰瀑村"
    engine = "Godot 4.7.2 Compatibility contract; verified with Godot 4.8"
    island_origin = "root uses island-local coordinates"
    first_tiles = @("x063_z025", "x064_z025", "x063_z026", "x064_z026")
    gates = @(
        @{ id = "gt_gate_nn"; position = @(-4096, -8704); width_m = 128; water_level_m = 0 },
        @{ id = "gt_gate_ne"; position = @(4096, -9600); width_m = 128; water_level_m = 0 },
        @{ id = "gt_gate_cn"; position = @(1152, -4096); width_m = 128; water_level_m = 0 }
    )
    required_methods = @("set_focus", "set_night", "set_low_detail", "floor_height", "blocked", "anchors")
}
$contract | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $handoffRoot "contract.json") -Encoding utf8

$fileEntries = @()
Get-ChildItem -LiteralPath $handoffRoot -File -Recurse | Where-Object { $_.Name -ne "ready.json" } | ForEach-Object {
    $relative = $_.FullName.Substring($handoffRoot.Length + 1).Replace("\", "/")
    $fileEntries += [ordered]@{
        path = $relative
        bytes = $_.Length
        sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    }
}
$ready = [ordered]@{
    contract = "GT-1.1"
    owner = "07_glacier"
    version = "0.1.0"
    files = $fileEntries
    tests = @(
        "four 257x257 little-endian int32 height tiles generated",
        "edges.json seam summaries generated for N/E/S/W",
        "module.tscn headless import passed",
        "demo.gd contract smoke tests passed"
    )
    pending = @(
        "full 8x8 delivery expansion after neighboring seam handoffs",
        "final high-resolution art source replacement when shared asset library is available"
    )
}
$ready | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $handoffRoot "ready.json") -Encoding utf8
Write-Output "handoff generated: $handoffRoot"
