# 串行、无窗口、不导入。普通复测仅写独立 .local 和测试专用微型档。
param([switch]$Record42)
. (Join-Path $PSScriptRoot '42_env.ps1')
if (!(Test-Path -LiteralPath $Godot42 -PathType Leaf)) { throw '需要可用的 Godot 控制台程序' }
$id42=[DateTime]::UtcNow.Ticks.ToString()
if ($Record42) {
    if ((Test-Path -LiteralPath 'ready.json') -or (Split-Path -Leaf $Work42) -ne '42_inkreef') {throw '封版复测只能写 .local'}
    $folder42=Join-Path $Work42 'proof/42_final'
} else {
    $folder42=Join-Path $Work42 ('.local/check_'+$id42)
}
New-Item -ItemType Directory -Path $folder42 -Force | Out-Null
if (Test-Path -LiteralPath (Join-Path $folder42 '42_suite.json')) {throw '保留本次目录已有的完整记录'}
$version42=(& $Godot42 --version | Out-String).Trim()
$started42=[DateTime]::UtcNow.ToString('o')
$tests42=@()
function Invoke-InkreefEvidence {
    param([string]$Label42,[string[]]$Options42,[string]$Summary42='')
    $log42=Join-Path $folder42 ($Label42+'.txt')
    if (Test-Path -LiteralPath $log42) {throw "已存在 $Label42，保留原件"}
    $args42=@('--headless','--path','project','--fixed-fps','60')+$Options42
    $clock42=[System.Diagnostics.Stopwatch]::StartNew()
    $lines42=@(& $Godot42 @args42 2>&1 | ForEach-Object { $_.ToString() })
    $code42=$LASTEXITCODE
    $clock42.Stop()
    $faults42=@($lines42 | Where-Object {$_ -match 'SCRIPT ERROR:|ERROR:|WARNING:|^失败　|^FATAL:|^行走中止|^崩溃'})
    $reports42=@($lines42 | Where-Object {$_ -match $Summary42})
    $ok42=($code42 -eq 0 -and $faults42.Count -eq 0 -and ($Summary42 -eq '' -or $reports42.Count -eq 1))
    if ($lines42 -match '(?i)(?:[a-z]:[\\/][a-z0-9_.-]+[\\/]|[\\/]Users[\\/]|AppData[\\/])') {
        throw '程序输出含本机路径，拒绝记录'
    }
    $lines42 | Set-Content -LiteralPath $log42 -Encoding utf8
    Write-Host "$Label42  退出 $code42  诊断 $($faults42.Count)  用时 $($clock42.ElapsedMilliseconds) 毫秒"
    if (!$ok42) {
        $faults42 | Select-Object -First 6 | ForEach-Object {Write-Host $_}
        throw "$Label42 未通过，请按原始记录核验"
    }
    return [ordered]@{test=$Label42;command='godot '+($args42 -join ' ');code=$code42;diagnostics=$faults42.Count;complete=$ok42;elapsed_ms=$clock42.ElapsedMilliseconds;proof=$Label42+'.txt';sha256=(Get-FileHash -LiteralPath $log42 -Algorithm SHA256).Hash.ToLowerInvariant()}
}
$tests42+=Invoke-InkreefEvidence -Label42 '42_bare' -Options42 @('--scene','res://districts/glass_deep/42_inkreef/module.tscn','--quit-after','6') -Summary42 '^Godot Engine v'
$tests42+=Invoke-InkreefEvidence -Label42 '42_guest' -Options42 @('--quit-after','20','--','--guest') -Summary42 '^Godot Engine v'
$tests42+=Invoke-InkreefEvidence -Label42 '42_models' -Options42 @('--script','res://tests/42_assets.gd','--quit-after','220') -Summary42 '^异常 \[\]'
$tests42+=Invoke-InkreefEvidence -Label42 '42_ground' -Options42 @('--script','res://tests/42_ground_probe.gd','--quit-after','230') -Summary42 '^地坪面 '
$tests42+=Invoke-InkreefEvidence -Label42 '42_fabric' -Options42 @('--script','res://tests/42_fabric.gd','--quit-after','260') -Summary42 '^42 落点与穿面汇总　.*"errors":\[\]'
$tests42+=Invoke-InkreefEvidence -Label42 '42_audio' -Options42 @('--script','res://tests/42_audio.gd','--quit-after','220') -Summary42 '^42 音频汇总　.*"issues":\[\]'
$tests42+=Invoke-InkreefEvidence -Label42 '42_controls' -Options42 @('--script','res://tests/42_controls.gd','--quit-after','3000') -Summary42 '^42 操作汇总　.*"errors":\[\]'
$tests42+=Invoke-InkreefEvidence -Label42 '42_view' -Options42 @('--script','res://tests/42_frames.gd','--quit-after','350') -Summary42 '^42 机位汇总　.*"errors":\[\].*"rendered":false'
$tests42+=Invoke-InkreefEvidence -Label42 '42_depart' -Options42 @('--script','res://tests/42_return.gd','--quit-after','22000','--','leave42',$id42) -Summary42 '^42 离庭存退　.*"ending":true'
$tests42+=Invoke-InkreefEvidence -Label42 '42_resume' -Options42 @('--script','res://tests/42_return.gd','--quit-after','240','--','resume42',$id42) -Summary42 '^42 重进汇总　.*"errors":\[\]'
$tests42+=Invoke-InkreefEvidence -Label42 '42_trace' -Options42 @('--script','res://tests/verify.gd','--quit-after','240000','--','--normal-clock42','--trace42') -Summary42 '^42 启动回归汇总　通过 [1-9]\d*　失败 0　'
$summaryFile42=[ordered]@{owner='42_inkreef';engine=$version42;started_utc=$started42;finished_utc=[DateTime]::UtcNow.ToString('o');mode='无窗口串行，物理步长 1/60 秒，未使用 GPU';tests=$tests42}
$summaryFile42 | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $folder42 '42_suite.json') -Encoding utf8
Write-Host '完成串行核验' ([IO.Path]::GetRelativePath($Work42,$folder42))
