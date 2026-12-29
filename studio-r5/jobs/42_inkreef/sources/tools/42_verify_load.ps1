# 在组根运行。顺序执行三个无窗口进程，不启动编辑器、不导入资源。
. (Join-Path $PSScriptRoot '42_env.ps1')
if (!(Test-Path -LiteralPath $Godot42)) { throw '未定位 Godot，可在本次进程传入 INK42_GODOT' }
$proofPath42=Join-Path $Work42 ('.local/load_'+[DateTime]::UtcNow.Ticks)
New-Item -ItemType Directory -Path $proofPath42 -Force | Out-Null
$version42=(& $Godot42 --version | Out-String).Trim()
$report42=@()
function Invoke-InkreefHeadlessCheck {
    param([string]$Title,[string[]]$Arguments,[bool]$RequireSummary)
    $base42=@('--headless','--path','project')
    $record42=Join-Path $proofPath42 ($Title+'.txt')
    $capture42=@(& $Godot42 @base42 @Arguments 2>&1 | ForEach-Object { $_.ToString() })
    $rc42=$LASTEXITCODE
    $capture42 | Set-Content -LiteralPath $record42 -Encoding utf8
    $problems42=@($capture42 | Where-Object {$_ -match 'SCRIPT ERROR:|ERROR:|WARNING:|^失败　|^FATAL:'})
    $summary42=@($capture42 | Where-Object {$_ -match '42 启动回归汇总　通过 [1-9]\d*　失败 0　'})
    $complete42=$rc42 -eq 0 -and $problems42.Count -eq 0 -and (!$RequireSummary -or $summary42.Count -eq 1)
    $record=[ordered]@{test=$Title;command='godot '+(($base42+$Arguments) -join ' ');code=$rc42;diagnostics=$problems42.Count;complete=$complete42;proof=($Title+'.txt');sha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $record42).Hash.ToLowerInvariant()}
    Write-Host $Title "退出码 $rc42 诊断 $($problems42.Count)"
    if ($RequireSummary) { Write-Host ($summary42 -join '') }
    if (!$complete42) {
        $problems42 | Select-Object -First 8 | ForEach-Object {Write-Host $_}
        throw "$Title 验证失败，详见本组 .local 本次输出"
    }
    return $record
}
$report42+=Invoke-InkreefHeadlessCheck -Title '42_bare' -Arguments @('--scene','res://districts/glass_deep/42_inkreef/module.tscn','--quit-after','5') -RequireSummary $false
$report42+=Invoke-InkreefHeadlessCheck -Title '42_guest' -Arguments @('--quit-after','16','--','--guest') -RequireSummary $false
$report42+=Invoke-InkreefHeadlessCheck -Title '42_verify' -Arguments @('--fixed-fps','60','--script','res://tests/verify.gd','--','--short42') -RequireSummary $true
$manifest42=[ordered]@{owner='42_inkreef';version=$version42;utc=[DateTime]::UtcNow.ToString('o');kind='无窗口独立加载回归';tests=$report42}
$manifest42 | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $proofPath42 '42_launch.json') -Encoding utf8
