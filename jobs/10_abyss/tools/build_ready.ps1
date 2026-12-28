param(
	[string]$VersionRoot = (Join-Path $PSScriptRoot '..\handoff\v1')
)

$ErrorActionPreference = 'Stop'

function Get-Sha256([string]$path) {
	return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
}

$readyPath = Join-Path $VersionRoot 'ready.json'
$files = @(
	Get-ChildItem -LiteralPath $VersionRoot -File -Recurse |
		ForEach-Object {
			$relative = [System.IO.Path]::GetRelativePath($VersionRoot, $_.FullName).Replace('\', '/')
			if ($relative -ne 'ready.json') {
				[ordered]@{
					path = $relative
					bytes = $_.Length
					sha256 = Get-Sha256 $_.FullName
				}
			}
		} |
		Where-Object { $null -ne $_ }
)

[ordered]@{
	contract = 'GT-1.1'
	owner = '10_abyss'
	version = 'v1'
	files = $files
	tests = @(
		'tools/validate_module.ps1',
		'tools/generate_tiles.ps1',
		'静态验证：4 个 257×257 高程块、边界摘要、锚点前缀、通水口净空数据'
	)
	pending = @(
		'本机未安装 Godot 4.7.2，未做引擎内播放、相机穿顶和实际断线恢复验证',
		'水下玩法接口未接入，只交付干洞、可游水槽、露天回廊和潮位数据',
		'ES/SE 通水口目前以锚点与交接数据保留净空，待全岛接入时由总装场景完成海床连续化'
	)
} | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $readyPath -Encoding UTF8

Write-Output "Wrote $readyPath with $($files.Count) files"

