param([string]$Godot='')
# 独立轻测，全程串行，不执行导入、交互窗口、真绘或导出。
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$runner=Join-Path $PSScriptRoot '21_headless.ps1'
$cases=[ordered]@{
    geometry='21_geometry.log'
    probes='21_probes.log'
    assembly='21_assembly.log'
    shader='21_shader.log'
    sound='21_sound.log'
    smoke='21_smoke.log'
    inputs='21_inputs.log'
    ledger='21_ledger.log'
    contact='21_views.log'
    perf='21_bench_guard.log'
    walk='21_walk.log'
    game='21_game.log'
    wet='21_wet.log'
    verify='21_verify.log'
}
$frozen=Test-Path -LiteralPath (Join-Path $base 'ready.json')
foreach($case in $cases.Keys) {
    $args21=@('-NoProfile','-File',$runner,'-Test',$case,'-Timeout','240')
    if (-not $frozen) {$args21+=@('-Log',$cases[$case])}
    if ($Godot) {$args21+=@('-Godot',$Godot)}
    $out=& pwsh @args21
    if($LASTEXITCODE -ne 0) {
        Write-Output $out
        throw "第 21 组轻测 $case 未通过。请先查看本组 proof 下的原始日志。"
    }
    $result=$out | Where-Object {$_ -match '\S'} | Select-Object -Last 1
    Write-Output "通过  $case  $result"
}
if (-not $frozen) {
    $connectionLog='21_relay.log'
} else {
    $connectionLog=''
}
$relayArgs=@('-NoProfile','-File',(Join-Path $PSScriptRoot '21_relay.ps1'))
if($connectionLog) {$relayArgs+=@('-Log',$connectionLog)}
if($Godot) {$relayArgs+=@('-Godot',$Godot)}
$out=& pwsh @relayArgs
if($LASTEXITCODE -ne 0 -or ($out -join "`n") -notmatch '21_RELAY_OK'){
    Write-Output $out
    throw '第 21 组四段跨进程存退测试未通过。'
}
Write-Output '通过  relay  21_RELAY_OK'
Write-Output '21_SUITE_OK'
