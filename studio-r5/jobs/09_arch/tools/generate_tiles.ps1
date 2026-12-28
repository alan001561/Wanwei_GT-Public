$ErrorActionPreference = "Stop"
$jobRoot = Split-Path -Parent $PSScriptRoot

$tileNames = @("x103_z065", "x103_z066", "x104_z065", "x104_z066")

function Get-HeightMillimeters([int]$ix, [int]$iz, [int]$x, [int]$z) {
    $worldX = $ix * 256 + $x
    $worldZ = $iz * 256 + $z
    $localX = $worldX - 10240
    $localZ = $worldZ - 512
    $rock = 0
    $distance = [Math]::Sqrt([double]($localX * $localX + $localZ * $localZ))
    if ($distance -lt 86.0) {
        $rock = [int](3800.0 - $distance * 21.0)
    }
    $ridge = [int](220.0 * [Math]::Sin($worldX / 47.0) + 140.0 * [Math]::Cos($worldZ / 61.0))
    $port = 0
    if ([Math]::Abs($localX + 42) -lt 34 -and [Math]::Abs($localZ + 52) -lt 24) {
        $port = 1200
    }
    return [int](-12000 + $rock + $ridge + $port)
}

foreach ($tileName in $tileNames) {
    if ($tileName -notmatch '^x(\d+)_z(\d+)$') {
        throw "Invalid tile name: $tileName"
    }
    $ix = [int]$Matches[1]
    $iz = [int]$Matches[2]
    $bytes = New-Object byte[] (257 * 257 * 4)
    $offset = 0
    for ($z = 0; $z -le 256; $z++) {
        for ($x = 0; $x -le 256; $x++) {
            $height = Get-HeightMillimeters $ix $iz $x $z
            $bytes[$offset + 0] = [byte]($height -band 0xff)
            $bytes[$offset + 1] = [byte](($height -shr 8) -band 0xff)
            $bytes[$offset + 2] = [byte](($height -shr 16) -band 0xff)
            $bytes[$offset + 3] = [byte](($height -shr 24) -band 0xff)
            $offset += 4
        }
    }
    $rootTile = Join-Path $jobRoot "tiles\$tileName"
    New-Item -ItemType Directory -Force -Path $rootTile | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $rootTile "height_mm.i32"), $bytes)
    Write-Output "$tileName height_mm.i32 264196 bytes"
}

function Get-EdgeBytes([byte[]]$source, [string]$edge) {
    $result = New-Object byte[] (257 * 4)
    $targetOffset = 0
    for ($index = 0; $index -le 256; $index++) {
        if ($edge -eq "N") {
            $sourceIndex = $index * 4
        } elseif ($edge -eq "S") {
            $sourceIndex = (256 * 257 + $index) * 4
        } elseif ($edge -eq "W") {
            $sourceIndex = ($index * 257) * 4
        } else {
            $sourceIndex = ($index * 257 + 256) * 4
        }
        [Array]::Copy($source, $sourceIndex, $result, $targetOffset, 4)
        $targetOffset += 4
    }
    return $result
}

function Get-Hash([byte[]]$data) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($sha.ComputeHash($data))).Replace("-", "").ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Get-NormalHash() {
    $normalBytes = New-Object byte[] (257 * 6)
    for ($index = 0; $index -lt 257; $index++) {
        $normalBytes[$index * 6 + 0] = 0
        $normalBytes[$index * 6 + 1] = 0
        $normalBytes[$index * 6 + 2] = 255
        $normalBytes[$index * 6 + 3] = 127
        $normalBytes[$index * 6 + 4] = 0
        $normalBytes[$index * 6 + 5] = 0
    }
    return Get-Hash $normalBytes
}

$normalHash = Get-NormalHash
foreach ($tileName in $tileNames) {
    $tilePath = Join-Path $jobRoot "tiles\$tileName\height_mm.i32"
    $source = [IO.File]::ReadAllBytes($tilePath)
    $ix = [int]($tileName.Substring(1, 3))
    $iz = [int]($tileName.Substring(6, 3))
    $edges = [ordered]@{}
    foreach ($edge in @("N", "E", "S", "W")) {
        $edgeIndex = Get-Hash (Get-EdgeBytes $source $edge)
        $materialState = New-Object byte[] (257 * 4)
        for ($index = 0; $index -lt 257; $index++) {
            $materialState[$index * 4 + 0] = 1
            $materialState[$index * 4 + 1] = 0
            $materialState[$index * 4 + 2] = 0
            $materialState[$index * 4 + 3] = 0
        }
        if ($edge -eq "N" -or $edge -eq "S") {
            $edgeZ = $iz
            if ($edge -eq "S") { $edgeZ = $iz + 1 }
            $edgeId = "H{0:D3}_{1:D3}" -f $ix, $edgeZ
            $edgeOrder = "+X"
        } else {
            $edgeX = $ix
            if ($edge -eq "E") { $edgeX = $ix + 1 }
            $edgeId = "V{0:D3}_{1:D3}" -f $edgeX, $iz
            $edgeOrder = "+Z"
        }
        $edges[$edge] = [ordered]@{
            edge_id = $edgeId
            order = $edgeOrder
            material_sha256 = Get-Hash $materialState
            normal_sha256 = $normalHash
            roads = @()
            waterways = @()
        }
    }
    $originX = ($ix * 256) - 16384
    $originZ = ($iz * 256) - 16384
    $record = [ordered]@{
        version = 1
        tile_id = $tileName
        has_ground = $true
        origin_xz_m = @($originX, $originZ)
        edges = $edges
    }
    $json = $record | ConvertTo-Json -Depth 8
    $rootTile = Join-Path $jobRoot "tiles\$tileName"
    Set-Content -LiteralPath (Join-Path $rootTile "edges.json") -Value $json -Encoding UTF8
    Write-Output "$tileName edges.json generated"
}
