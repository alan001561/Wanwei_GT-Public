# 只跑隔离无窗口检查。无导入、渲染、烘焙或外部依赖安装。
[CmdletBinding()]
param(
    [ValidatePattern('^44_[a-z0-9_]{1,36}$')][string]$Label = '44_r5',
    [ValidateSet('All','Sources','Scenes','Play','Roads','Smoke')][string]$Part = 'All'
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '44_env.ps1')
if ($Part -ne 'Sources' -and -not (Test-Path -LiteralPath $Godot44 -PathType Leaf)) {throw '本机 Godot 控制台程序不可用'}
$sealed44=$Area44 -ne $Work44 -or (Test-Path -LiteralPath 'ready.json' -PathType Leaf)
if ($sealed44) {
    $script:Evidence44=Join-Path $Work44 '_local\复跑'
    [void][IO.Directory]::CreateDirectory($Evidence44)
}
if (Get-ChildItem -LiteralPath $Evidence44 -File -Filter "${Label}_*.log") {
    $Label=$Label+'_'+[guid]::NewGuid().ToString('N').Substring(0,8)
}
$encoding44=[Text.UTF8Encoding]::new($false)
$base44=(Get-Location).Path
$mark44=[Collections.Generic.List[object]]::new()
$log44ForStep=[Collections.Generic.Dictionary[string,string]]::new()
$engine44=if($Part -ne 'Sources'){[string](& $Godot44 --version)}else{'未调用'}
$node44=if($Part -in @('Sources','All','Smoke')){[string](& node --version)}else{'未调用'}
Write-Output "本组串行轻测 $Label  $Part  Godot $engine44  Node.js $node44"

function Confirm-MirrorCourtRun {
    param([string]$Id,[string]$Text,[string]$Marker,[string]$Mode)
    if ($Text -match '(?im)^\s*(?:SCRIPT ERROR|SHADER ERROR|ERROR|WARNING|FATAL|44 .{0,9}失败 )\b') {throw "$Id 含引擎或测试错误"}
    if (-not $Text.Contains($Marker)) {throw "$Id 缺少完成标记 $Marker"}
    $log44ForStep[$Id]=$Text
    $mark44.Add([ordered]@{id=$Id;mode=$Mode;marker=$Marker;log="${Label}_$Id.log";ok=$true})
    Write-Output "$Id  $Marker"
}

function Invoke-MirrorCourtSource {
    param([string]$Id,[string]$Path,[string]$Marker,[string[]]$ExtraArgs=@())
    $data44=& node $Path @ExtraArgs 2>&1
    $exit44=$LASTEXITCODE
    $text44=(@($data44|ForEach-Object {([string]$_).Replace($base44,'<本组>').Replace($Work44,'<工作根>')}) -join "`n")+"`n"
    [IO.File]::WriteAllText((Join-Path $Evidence44 "${Label}_$Id.log"),$text44,$encoding44)
    if($exit44 -ne 0){throw "$Id 源件核验失败，退出值 $exit44"}
    Confirm-MirrorCourtRun $Id $text44 $Marker '本地源件回读'
}

function Invoke-MirrorCourtCase {
    param([string]$Id,[string]$Scene,[int]$Limit,[string]$Marker,[string[]]$UserArgs=@(),[switch]$RealTime)
    $opts44=@()
    if(-not $RealTime){$opts44+=@('--fixed-fps','60')}
    if($Scene){$opts44+=@('--script',('res://tests/'+$Scene+'.gd'))}
    if($Limit -gt 0){$opts44+=@('--quit-after',[string]$Limit)}
    if($UserArgs.Count){$opts44+=@('--')+$UserArgs}
    $text44=Invoke-MirrorCourtGodot -LogName "${Label}_$Id" -Options $opts44 -Standard:($Id -eq 'verify')
    $mode44=if($RealTime){'无窗口实时'}else{'无窗口固定物理步'}
    Confirm-MirrorCourtRun $Id $text44 $Marker $mode44
}

if($Part -in @('All','Sources')) {
    Invoke-MirrorCourtSource 'seal' 'sources/workshop/44_seal.mjs' '44_SEAL_PASS'
    Invoke-MirrorCourtSource 'floor' 'sources/workshop/44_floor.mjs' '44_FLOOR_PASS'
    Invoke-MirrorCourtSource 'tide' 'sources/workshop/44_tide.mjs' '44_TIDE_PASS'
    Invoke-MirrorCourtSource 'inlay' 'sources/workshop/44_inlay.mjs' '44_INLAY_PASS'
    Invoke-MirrorCourtSource 'contact' 'sources/tools/44_contact.mjs' '44_CONTACT_PASS'
    Invoke-MirrorCourtSource 'boundaries' 'sources/tools/44_boundaries.mjs' '44_BOUNDARY_PASS'
}
if($Part -in @('All','Sources','Smoke')) {
    Invoke-MirrorCourtSource 'audit' 'sources/tools/44_audit.mjs' '44_AUDIT_PASS'
    if($sealed44){Invoke-MirrorCourtSource 'masters' 'sources/tools/44_masters.mjs' '44_MASTER_PASS' @('--sealed')}
    else{Invoke-MirrorCourtSource 'masters' 'sources/tools/44_masters.mjs' '44_MASTER_PASS'}
}
if($Part -in @('All','Scenes','Smoke')) {
    Invoke-MirrorCourtCase 'boot' '' 12 '44_独立试玩已就绪' @('--guest')
    Invoke-MirrorCourtCase 'models' '44_library_test' 50 '44_LIBRARY_PASS'
    Invoke-MirrorCourtCase 'verify' 'verify' 0 '44_VERIFY_PASS' -RealTime
}
if($Part -in @('All','Scenes')) {
    Invoke-MirrorCourtCase 'map' '44_compass' 920 '44_COMPASS_PASS'
    Invoke-MirrorCourtCase 'poses' '44_sampling' 510 '44_POSES_PASS'
    Invoke-MirrorCourtCase 'sound' '44_ears' 2400 '44_SOUND_PASS' -RealTime
}
if($Part -in @('All','Play')) {
    Invoke-MirrorCourtCase 'records' '44_records' 1500 '44_RECORDS_PASS'
    $tag44='--ticket='+[guid]::NewGuid().ToString('N').Substring(0,24)
    Invoke-MirrorCourtCase 'exit' '44_records' 420 '44_EXIT_REQUESTED' @('--depart',$tag44)
    Invoke-MirrorCourtCase 'read' '44_records' 420 '44_REENTRY_PASS' @('--resume',$tag44)
    $tag44='--ticket='+[guid]::NewGuid().ToString('N').Substring(0,24)
    Invoke-MirrorCourtCase 'courts' '44_courts' 65000 '44_COURTS_PASS' @($tag44)
    if(-not $log44ForStep['courts'].Contains('44_FEAST_EXIT_REQUESTED')){throw '八庭未按归程钟菜单结束'}
    Invoke-MirrorCourtCase 'feast' '44_records' 500 '44_FEAST_REENTRY_PASS' @('--resume-feast',$tag44)
    $hash44=[regex]::Match($log44ForStep['courts'],'完整归席快照 ([a-f0-9]{64})').Groups[1].Value
    if($hash44.Length -ne 64 -or -not $log44ForStep['feast'].Contains("完整归席快照 $hash44")) {throw '跨进程完整快照摘要不符'}
}
if($Part -in @('All','Roads')){
    Invoke-MirrorCourtCase 'loops' '44_loops' 1600 '44_LOOPS_PASS'
    Invoke-MirrorCourtCase 'traverse' '44_traverse' 3700 '44_TRAVERSE_PASS'
}
$meta44=[ordered]@{label=$Label;part=$Part;godot=$engine44;node=$node44;packaged=$sealed44;tests=$mark44}
[IO.File]::WriteAllText((Join-Path $Evidence44 "${Label}_suite.json"),($meta44 | ConvertTo-Json -Depth 5)+"`n",$encoding44)
Write-Output "44_SUITE_PASS  $($mark44.Count)  $Label"
