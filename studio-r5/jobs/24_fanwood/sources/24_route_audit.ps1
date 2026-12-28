param([string]$Text,[switch]$SelfTest)
# 只读复算。直接读日志的每段起止格，不依赖 Godot、场景或引擎内存中的计数器。
$ErrorActionPreference='Stop'
if (!$Text) {
    $logfile=Join-Path $PSScriptRoot '../proof/24_final_walk.log'
    if (!(Test-Path -LiteralPath $logfile)) { $logfile=Join-Path $PSScriptRoot '../proof/24_route_walk.log' }
    $Text=[IO.File]::ReadAllText($logfile)
}
if ($Text -notmatch '(?m)^exit=0\s*$' -or $Text -notmatch '24_fanwood 四口实走通过' -or $Text -match 'ERROR:|(?m)^失败  ') {
    throw '缺失成功运行的原始回执。'
}
$outbound=[ordered]@{
    D23_24=@(0,1,2,3,4,11,12,13,14)
    D24_25=@(0,1,15,16,17,18)
    D19_24=@(7,8,9,19,20,21,22)
    D24_29=@(23,24,25,26)
}
$plan=[Collections.Generic.Queue[string]]::new()
foreach ($gate in $outbound.Keys) {
    $sequence=$outbound[$gate].Clone()
    foreach ($phase in '去程','返程') {
        foreach ($id in $sequence) {
            # 路表 7 号按 fork→home 编排，北线去程反向使用。
            $flag=if (($id -eq 7) -xor ($phase -eq '返程')) { 2 } else { 1 }
            $plan.Enqueue("$gate $phase $id $flag")
        }
        [array]::Reverse($sequence)
    }
    foreach ($event in '止步','转身','单程') {
        $count=if ($event -eq '单程') { 2 } else { 1 }
        if ([regex]::Matches($Text,"(?m)^$event  $gate  ").Count -ne $count) { throw "$gate $event 证据缺项或重复。" }
    }
}
foreach ($event in '桥上去程','桥上返程','桥下去程','桥下返程') {
    if ([regex]::Matches($Text,"(?m)^穿过桥区  \S+  $event  ").Count -ne 1) { throw "$event 缺少实际足点。" }
}
$sets=@{}
$raw=0
$lines=0
foreach ($line in $Text -split '\r?\n') {
    if (!$line.StartsWith('区间  ')) { continue }
    $fields=$line -split '\s+'
    if ($fields.Length -ne 7 -or !$plan.Count -or $plan.Dequeue() -cne ($fields[1..4] -join ' ')) { throw "路段顺序、方向或口名异常，记录序号 $lines" }
    $id=[int]$fields[3]
    $mask=[int]$fields[4]
    $pass=0
    if (!$sets.ContainsKey($id)) { $sets[$id]=@{} }
    $row=$sets[$id]
    foreach ($span in $fields[6].Split(';')) {
        if ($span -notmatch '^(\d+),(\d+),(\d+)$') { throw "区间格式错误 $span" }
        $piece=[int]$Matches[1]
        $lo=[int]$Matches[2]
        $hi=[int]$Matches[3]
        if ($hi -le $lo -or $hi -gt 100) { throw "区间越界 $span" }
        $pass+=$hi-$lo
        for ($cell=$lo; $cell -lt $hi; $cell++) {
            $key="$piece,$cell"
            $row[$key]=[int]$row[$key] -bor $mask
        }
    }
    if ($pass -le 0 -or $pass -ne [int]$fields[5]) { throw "实走区间合计不符，路号 $id" }
    $raw+=$pass
    $lines++
}
if ($plan.Count -or $sets.Count -ne 24) { throw '实走记录不完整。' }
$unique=0
$both=0
foreach ($id in $sets.Keys) {
    $values=$sets[$id].Values
    $overlap=0
    $forward=0
    $reverse=0
    foreach ($value in $values) {
        if ($value -eq 3) { $overlap++ }
        if ($value -band 1) { $forward++ }
        if ($value -band 2) { $reverse++ }
    }
    $rowText="(?m)^分账  $id  \S+  正向格 $forward  逆向格 $reverse  并集格 $($values.Count)  双向格 $overlap\s*$"
    if ($overlap -le 0 -or $Text -notmatch $rowText) { throw "双向分账不符，路号 $id" }
    $both+=$overlap
    $unique+=$values.Count
}
$summary="账本  单格米 0.5  入账格 $raw  唯一格 $unique  双向格 $both  重复格 $($raw-$unique)"
if (!$Text.Contains($summary) -or $both -lt 12000) { throw '去重总数不符或双向共同覆盖小于 6000 米。' }
$meters=0.0
$ticks=0
foreach ($trip in [regex]::Matches($Text,'(?m)^单程  .+?物理步 (\d+)  实走 ([\d.]+) 米')) {
    $meters+=[double]$trip.Groups[2].Value
    $ticks+=[int]$trip.Groups[1].Value
}
if ($Text -notmatch "实走汇总  到口 4  回出生 4  总步数 $ticks  累计 ([\d.]+) 米  移动器 ([\d.]+) 米  去重 ([\d.]+) 米  其中双向均走完 ([\d.]+) 米" -or
    [math]::Abs($meters-[double]$Matches[1]) -gt .005 -or [double]$Matches[1] -ne [double]$Matches[2] -or
    $unique/2 -ne [double]$Matches[3] -or $both/2 -ne [double]$Matches[4] -or $raw/2 -gt $meters) {
    throw '八程步数或米数与逐帧总账不符。'
}
Write-Output "离线复算通过  $lines 条方向记录  $($sets.Count) 条无向路  $ticks 个物理步  去重 $($unique/2) 米  双向共同覆盖 $($both/2) 米"
if ($SelfTest) {
    # 只改内存副本。反例使用真实通过日志和首次中断记录，没有另造成功记录。
    $first=($Text -split '\r?\n' | Where-Object { $_.StartsWith('区间  ') } | Select-Object -First 1)
    $fields=$first -split '\s+'
    $pieces=$fields[6].Split(';')
    $part=$pieces[0].Split(',')
    $part[2]=[string]([int]$part[2]-1)
    $pieces[0]=$part -join ','
    $bad=[ordered]@{
        '中断原始记录'=[IO.File]::ReadAllText((Join-Path $PSScriptRoot '../proof/24_route_before.log'))
        '缺少首段'=$Text.Replace($first,'')
        '重复首段'=$Text.Replace($first,"$first`n$first")
        '区间少走'=$Text.Replace($first,$first.Replace($fields[6],($pieces -join ';')))
        '方向颠倒'=$Text.Replace($first,$first.Replace('  0  1  ','  0  2  '))
        '缺桥下返程'=$Text.Replace('桥下返程','')
        '里程误标'=($Text -replace '去重 [\d.]+ 米','去重 0.0 米')
    }
    foreach ($label in $bad.Keys) {
        $rejected=$false
        try { & $PSCommandPath -Text $bad[$label] | Out-Null }
        catch {
            $rejected=$true
            Write-Output "拒绝 $label  $($_.Exception.Message)"
        }
        if (!$rejected) { throw "未拒绝 $label" }
    }
    Write-Output '只读复算和内存反例通过。原始日志未改写。'
}
