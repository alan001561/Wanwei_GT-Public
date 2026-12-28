param(
	[string]$Root = (Join-Path $PSScriptRoot '..')
)

$ErrorActionPreference = 'Stop'
$projectRoot = Join-Path $Root 'project'
$moduleRoot = Join-Path $projectRoot 'districts\glass_tide\modules\10_abyss'
$handoffRoot = Join-Path $Root 'handoff\v1'
$failures = New-Object System.Collections.Generic.List[string]
$checks = New-Object System.Collections.Generic.List[object]

function Check([string]$name, [bool]$passed, [string]$detail) {
	$script:checks.Add([ordered]@{
		name = $name
		passed = $passed
		detail = $detail
	})
	if (-not $passed) { $script:failures.Add(("{0}: {1}" -f $name, $detail)) }
}

Check 'project.godot' (Test-Path (Join-Path $projectRoot 'project.godot')) 'Godot 项目文件存在'
Check 'module.tscn' (Test-Path (Join-Path $moduleRoot 'module.tscn')) '模块场景存在'
$scriptText = Get-Content -LiteralPath (Join-Path $moduleRoot 'abyss_module.gd') -Raw
foreach ($method in @('set_focus', 'set_night', 'set_low_detail', 'floor_height', 'blocked', 'anchors')) {
	Check "contract.$method" ($scriptText -match "func $method\(") "模块脚本提供 $method"
}
Check 'scene-root' ((Get-Content -LiteralPath (Join-Path $moduleRoot 'module.tscn') -Raw) -match '\[node name="AbyssModule" type="Node3D"\]') '运行入口根节点为 Node3D'

$expectedTiles = @('x100_z103', 'x101_z103', 'x100_z104', 'x101_z104')
foreach ($tile in $expectedTiles) {
	$heightPath = Join-Path $handoffRoot "tiles\$tile\height_mm.i32"
	$edgesPath = Join-Path $handoffRoot "tiles\$tile\edges.json"
	$heightLength = if (Test-Path $heightPath) { (Get-Item $heightPath).Length } else { -1 }
	Check "$tile.height_mm" ($heightLength -eq 264196) "文件字节数=$heightLength，期望 264196"
	Check "$tile.edges" (Test-Path $edgesPath) 'edges.json 存在'
	if (Test-Path $edgesPath) {
		$edges = Get-Content -LiteralPath $edgesPath -Raw | ConvertFrom-Json
		Check "$tile.edge-version" ($edges.version -eq 1) "version=$($edges.version)"
		$edgeCount = @($edges.edges.PSObject.Properties).Count
		Check "$tile.edge-count" ($edgeCount -eq 4) "边数量=$edgeCount"
	}
}

$seams = @(
	@('x100_z103', 'E', 'x101_z103', 'W'),
	@('x100_z104', 'E', 'x101_z104', 'W'),
	@('x100_z103', 'S', 'x100_z104', 'N'),
	@('x101_z103', 'S', 'x101_z104', 'N')
)
foreach ($seam in $seams) {
	$left = Get-Content -LiteralPath (Join-Path $handoffRoot "tiles\$($seam[0])\edges.json") -Raw | ConvertFrom-Json
	$right = Get-Content -LiteralPath (Join-Path $handoffRoot "tiles\$($seam[2])\edges.json") -Raw | ConvertFrom-Json
	$leftEdge = $left.edges.$($seam[1])
	$rightEdge = $right.edges.$($seam[3])
	$materialMatch = $leftEdge.material_sha256 -eq $rightEdge.material_sha256
	$normalMatch = $leftEdge.normal_sha256 -eq $rightEdge.normal_sha256
	Check "seam-$($seam[0])-$($seam[1])" ($materialMatch -and $normalMatch) "材质一致=$materialMatch，法线一致=$normalMatch"
}

$anchors = Get-Content -LiteralPath (Join-Path $projectRoot 'data\anchors.json') -Raw | ConvertFrom-Json
$anchorIds = @($anchors.anchors | ForEach-Object { $_.id })
Check 'anchor-prefix' (($anchorIds | Where-Object { $_ -notlike '10_abyss*' }).Count -eq 0) "锚点数量=$($anchorIds.Count)"
Check 'breath-platforms' (($anchorIds | Where-Object { $_ -like '*breath*' }).Count -ge 3) '至少三处呼吸平台锚点'
Check 'return-paths' (($anchorIds | Where-Object { $_ -like '*return_side*' }).Count -ge 2) '至少两处可撤回侧道锚点'
$es = $anchors.anchors | Where-Object { $_.id -eq '10_abyss_tide_gate_es' }
$se = $anchors.anchors | Where-Object { $_.id -eq '10_abyss_tide_gate_se' }
Check 'gate-es' ($null -ne $es -and $es.position[0] -eq 10496.0 -and $es.position[2] -eq 4096.0) 'ES 通水口坐标正确'
Check 'gate-se' ($null -ne $se -and $se.position[0] -eq 4096.0 -and $se.position[2] -eq 9984.0) 'SE 通水口坐标正确'

$reportPath = Join-Path $handoffRoot 'validation_report.json'
[ordered]@{
	version = 1
	passed = ($failures.Count -eq 0)
	checks = $checks
	failures = @($failures)
} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding UTF8

if ($failures.Count -gt 0) {
	Write-Error (($failures -join [Environment]::NewLine))
	exit 1
}

Write-Output "PASS: $($checks.Count) checks; report=$reportPath"

