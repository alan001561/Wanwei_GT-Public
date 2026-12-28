param([string]$Godot='', [string]$Log='')
# 不启动并行任务。四段都必须是新进程，只能共用本次创建的测试档。
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$slot='relay_'+[Guid]::NewGuid().ToString('N')
if(Test-Path -LiteralPath (Join-Path $base "project/tests/.21test/$slot")) {throw '已有同名测试档'}
$runner=Join-Path $PSScriptRoot '21_headless.ps1'
$lines=[Collections.Generic.List[string]]::new()
$bad=0
foreach($number in 1..4) {
    $args21=@('-NoProfile','-File',$runner,'-Test','relay','-Leg',$number,'-Slot',$slot,'-Timeout',160)
    if($Godot) {$args21+=@('-Godot',$Godot)}
    $report=& pwsh @args21
    $status=$LASTEXITCODE
    $lines.Add(($report -join "`n"))
    if($status -ne 0) {$bad+=1}
    Write-Output $report
    if($status -ne 0 -and ($report -join "`n") -notmatch '21_RELAY_LEG_FAILED') {break}
}
$mark=if($bad -eq 0 -and $lines.Count -eq 4) {'21_RELAY_OK'} else {'21_RELAY_FAILED'}
$lines.Add($mark)
if($Log) {
    if($Log -notmatch '^[A-Za-z0-9_][A-Za-z0-9_.-]*\.log$' -or (Test-Path -LiteralPath (Join-Path $base 'ready.json'))) {throw '只允许写入工作副本 proof 下的日志'}
    [IO.File]::WriteAllText((Join-Path $base "proof/$Log"), ($lines -join "`n")+"`n", [Text.UTF8Encoding]::new($false))
}
Write-Output $mark
if($bad -ne 0) {exit 1}
