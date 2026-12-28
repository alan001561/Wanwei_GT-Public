param(
	[string]$OutputRoot,
	[switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'

# 与 reef_layout.bed 及 reef_coast.seabed 共用 8 米格的西北至东南对角线。
$bedPoints = @{}
for ($z = 9976; $z -le 10504; $z += 8) {
	for ($x = 9208; $x -le 9736; $x += 8) {
		$cut = ($x - 9482.0 - ($z - 10182.0)) * 0.70710678
		$shelf = [Math]::Sin(($x - 9090.0) * 0.037) * 0.94 + [Math]::Cos(($z - 10060.0) * 0.061) * 0.72
		$trench = [Math]::Exp(-[Math]::Pow(($cut + 10.0) / 21.0, 2.0))
		$rim = [Math]::Min([Math]::Min($x - 9216, 9728 - $x), [Math]::Min($z - 9984, 10496 - $z))
		$t = [Math]::Clamp($rim / 42.0, 0.0, 1.0)
		$bedPoints[$z * 32768 + $x] = [double][float](-12.0 + (7.1 + $shelf - 13.0 * $trench) * $t * $t * (3 - 2 * $t))
	}
}

function Ground-Height([int]$x, [int]$z) {
	$u = $x % 8
	$v = $z % 8
	$key = ($z - $v) * 32768 + $x - $u
	$a = $bedPoints[$key]
	$c = $bedPoints[$key + 262152]
	if ($u -ge $v) {
		return ((8 - $u) * $a + ($u - $v) * $bedPoints[$key + 8] + $v * $c) / 8.0
	}
	return ((8 - $v) * $a + ($v - $u) * $bedPoints[$key + 262144] + $u * $c) / 8.0
}

function Material-State([double]$height) {
	if ($height -le -9500) { return 1 }
	if ($height -le -5200) { return 2 }
	return 3
}

function Edge-Hash([int[]]$states) {
	$buffer = New-Object byte[] ($states.Count * 4)
	$offset = 0
	foreach ($state in $states) {
		$bytes = [BitConverter]::GetBytes([uint32]$state)
		[Array]::Copy($bytes, 0, $buffer, $offset, 4)
		$offset += 4
	}
	$sha = [System.Security.Cryptography.SHA256]::Create()
	try {
		return ([BitConverter]::ToString($sha.ComputeHash($buffer))).Replace('-', '').ToLowerInvariant()
	}
	finally {
		$sha.Dispose()
	}
}

function Normal-Hash([int]$ix, [int]$iz, [string]$edge) {
	$buffer = New-Object byte[] (257 * 6)
	$offset = 0
	for ($i = 0; $i -lt 257; $i++) {
		$originX = ([int]$ix * 256) - 16384
		$originZ = ([int]$iz * 256) - 16384
		$x = if ($edge -in @('N', 'S')) { $originX + $i } else { $originX + $(if ($edge -eq 'W') { 0 } else { 256 }) }
		$z = if ($edge -in @('W', 'E')) { $originZ + $i } else { $originZ + $(if ($edge -eq 'N') { 0 } else { 256 }) }
		$left = Ground-Height ($x - 1) $z
		$right = Ground-Height ($x + 1) $z
		$up = Ground-Height $x ($z - 1)
		$down = Ground-Height $x ($z + 1)
		$dx = ($right - $left) * 0.5
		$dz = ($down - $up) * 0.5
		$nx_raw = -$dx
		$ny_raw = 1.0
		$nz_raw = -$dz
		$length = [Math]::Sqrt($nx_raw * $nx_raw + $ny_raw * $ny_raw + $nz_raw * $nz_raw)
		$nx = [int][Math]::Round($nx_raw / $length * 32767.0, 0, [MidpointRounding]::ToEven)
		$ny = [int][Math]::Round($ny_raw / $length * 32767.0, 0, [MidpointRounding]::ToEven)
		$nz = [int][Math]::Round($nz_raw / $length * 32767.0, 0, [MidpointRounding]::ToEven)
		[Array]::Copy([BitConverter]::GetBytes([int16]$nx), 0, $buffer, $offset, 2)
		[Array]::Copy([BitConverter]::GetBytes([int16]$ny), 0, $buffer, $offset + 2, 2)
		[Array]::Copy([BitConverter]::GetBytes([int16]$nz), 0, $buffer, $offset + 4, 2)
		$offset += 6
	}
	$sha = [System.Security.Cryptography.SHA256]::Create()
	try {
		return ([BitConverter]::ToString($sha.ComputeHash($buffer))).Replace('-', '').ToLowerInvariant()
	}
	finally {
		$sha.Dispose()
	}
}

if ($CheckOnly) {
	if ((Ground-Height 9216 10000) -ne -12 -or (Ground-Height 9472 10182) -gt -16) {
		throw '边界或海沟高程异常'
	}
	foreach ($iz in 103..104) {
		if ((Normal-Hash 100 $iz E) -ne (Normal-Hash 101 $iz W)) { throw "东西接缝异常 $iz" }
	}
	foreach ($ix in 100..101) {
		if ((Normal-Hash $ix 103 S) -ne (Normal-Hash $ix 104 N)) { throw "南北接缝异常 $ix" }
	}
	Write-Output '海床及四条共享边法线检查通过，未写入文件'
	return
}
if (-not $OutputRoot) { throw '请指定新快照的 -OutputRoot，或仅用 -CheckOnly 自检' }
New-Item -ItemType Directory -Force -Path $OutputRoot | Out-Null
$tileIndex = @()

foreach ($iz in 103..104) {
	foreach ($ix in 100..101) {
		$tileId = "x{0:D3}_z{1:D3}" -f $ix, $iz
		$tileDir = Join-Path $OutputRoot $tileId
		New-Item -ItemType Directory -Force -Path $tileDir | Out-Null
		$heights = New-Object double[] (257 * 257)
		$filePath = Join-Path $tileDir 'height_mm.i32'
		$stream = [System.IO.File]::Open($filePath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
		$writer = New-Object System.IO.BinaryWriter($stream)
		try {
			for ($row = 0; $row -lt 257; $row++) {
				for ($column = 0; $column -lt 257; $column++) {
					$x = $ix * 256.0 - 16384.0 + $column
					$z = $iz * 256.0 - 16384.0 + $row
					$heightMm = [int][Math]::Round((Ground-Height $x $z) * 1000.0, 0, [MidpointRounding]::ToEven)
					$heights[$row * 257 + $column] = $heightMm
					$writer.Write([int32]$heightMm)
				}
			}
		}
		finally {
			$writer.Dispose()
			$stream.Dispose()
		}

		$originX = ([int]$ix * 256) - 16384
		$originZ = ([int]$iz * 256) - 16384
		$edges = [ordered]@{
			version = 1
			tile_id = $tileId
			has_ground = $true
			origin_xz_m = @($originX, $originZ)
			edges = [ordered]@{}
		}
		foreach ($edge in @('N', 'E', 'S', 'W')) {
			$states = New-Object System.Collections.Generic.List[int]
			for ($i = 0; $i -lt 257; $i++) {
				$index = if ($edge -eq 'N') { $i } elseif ($edge -eq 'S') { 256 * 257 + $i } elseif ($edge -eq 'W') { $i * 257 } else { $i * 257 + 256 }
				$states.Add((Material-State $heights[$index]))
			}
			$edgeId = if ($edge -eq 'N') { "H{0:D3}_{1:D3}" -f $ix, $iz } elseif ($edge -eq 'S') { "H{0:D3}_{1:D3}" -f $ix, ($iz + 1) } elseif ($edge -eq 'W') { "V{0:D3}_{1:D3}" -f $ix, $iz } else { "V{0:D3}_{1:D3}" -f ($ix + 1), $iz }
			$edgeObject = [ordered]@{
				edge_id = $edgeId
				order = 'increasing'
				material_sha256 = Edge-Hash $states.ToArray()
				normal_sha256 = Normal-Hash $ix $iz $edge
				roads = @()
				waterways = @()
			}
			$edges.edges[$edge] = $edgeObject
		}
		$edges | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $tileDir 'edges.json') -Encoding UTF8
		$tileIndex += [ordered]@{
			tile_id = $tileId
			ix = $ix
			iz = $iz
			origin_xz_m = @($originX, $originZ)
			height_file = "$tileId/height_mm.i32"
			edges_file = "$tileId/edges.json"
		}
	}
}

[ordered]@{
	version = 1
	module = '10_abyss'
	coordinate_system = 'island_local'
	tile_size_m = 256
	tiles = $tileIndex
	sea_buffer_m = 384
} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $OutputRoot 'index.json') -Encoding UTF8

Write-Output "Generated $($tileIndex.Count) tiles in $OutputRoot"

