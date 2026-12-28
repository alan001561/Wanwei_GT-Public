#requires -Version 7.2
param(
    [ValidatePattern('^[a-zA-Z0-9_-]{1,22}$')][string]$Tag=('repeat'+[datetime]::UtcNow.ToString('MMddHHmmss')),
    [ValidateRange(1,9)][int]$PortRuns=1,
    [switch]$OnlyPort
)
$ErrorActionPreference='Stop'
$runner=Join-Path $PSScriptRoot 'run.ps1'
$results=@{baseline=@();candidate=@()}
function Pair([string]$batch,[string]$case,[string]$label,[int]$order=0) {
    $versions=@('baseline','candidate')
    if ($order%2) { [array]::Reverse($versions) }
    $first=$null
    foreach ($v in $versions) {
        $out=& $runner -Case $case -Version $v -Batch $batch -Tag $label
        $lines=($out -join "`n") -split '\r?\n'
        $summary=$lines -match '^R5_END'
        $signature=($lines -match '^INPUTS |^SHA256 .+ (probe|chart)\.gd$') -join '|'
        if (!$signature -or ($first -and $first -ne $signature)) { throw "试验输入不同 $batch $case" }
        $first=$signature
        if (!$summary -or ($v -eq 'candidate' -and $summary -notmatch 'failures=0(?:\s|$)')) { throw "候选未通过 $batch $case" }
        Write-Output "$batch $label $v $summary"
        if ($batch -eq 'fixed' -and $case -eq 'port') {
            $timing=($lines -match '^往返8次')[0]
            if ($timing -notmatch '总微秒=(\d+)') { throw '缺少往返计时' }
            $results[$v]+=[int]$Matches[1]
        }
    }
}
for ($i=0;$i -lt $PortRuns;$i++) { Pair fixed port "$Tag-$i" $i }
foreach ($v in 'baseline','candidate') {
    $times=@($results[$v] | Sort-Object)
    $mid=[int][math]::Floor($times.Count/2)
    $median=if ($times.Count%2) { $times[$mid] } else { ($times[$mid-1]+$times[$mid])/2 }
    Write-Output "$v 八次往返微秒 原序=$($results[$v] -join ',') 中位数=$median"
}
if (!$OnlyPort) {
    foreach ($case in 'coast','local','empty','chart') { Pair fixed $case $Tag }
    Pair current02 port $Tag
    Pair surface coast $Tag
    & $runner -Case interrupted -Version candidate -Batch fixed -Tag $Tag |
        Select-String '负例|R5_END'
}
