# 不启动引擎，从本区原始三维顶点和行走采样恢复每条边的实走值。
param([string]$Run='')
$ErrorActionPreference='Stop'
$content41=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$work41=[IO.DirectoryInfo]::new($content41)
if ($work41.Name -eq 'R5.41.2' -and $work41.Parent.Name -eq 'handoff' -and $work41.Parent.Parent.Name -eq '41_cedarpiazza') {
    $work41=$work41.Parent.Parent
}
$data41=Join-Path $content41 'proof/41_r5_2'
if ($Run) {
    if ($Run -notmatch '^run_[0-9]{13}$' -or $work41.Name -ne '41_cedarpiazza') {throw '本组运行编号不符'}
    $data41=Join-Path $work41.FullName "scratch/reports/$Run"
}
function Read-Cedar41WalkData {
    param([string]$Path)
    [IO.File]::ReadAllText($Path,[Text.UTF8Encoding]::new($false,$true))|ConvertFrom-Json -AsHashtable -Depth 32
}
function Measure-Cedar41Leg {
    param($A,$B)
    [math]::Sqrt([math]::Pow($A[0]-$B[0],2)+[math]::Pow($A[1]-$B[1],2)+[math]::Pow($A[2]-$B[2],2))
}
function Get-Cedar41Vertex {
    param($A)
    '{0},{1},{2}' -f [long][math]::Round($A[0]*1000),[long][math]::Round($A[1]*1000),[long][math]::Round($A[2]*1000)
}
function Get-Cedar41Pair {
    param([string]$A,[string]$B)
    if ([string]::CompareOrdinal($A,$B) -lt 0) {return "$A|$B"}
    return "$B|$A"
}
$city41=Read-Cedar41WalkData (Join-Path $content41 'project/districts/glass_deep/41_cedarpiazza/41_city.json')
$check41=Read-Cedar41WalkData (Join-Path $data41 '41_入口复验.json')
$trace41=Import-Csv -LiteralPath (Join-Path $data41 '41_走线.csv') -Encoding UTF8
$offset41=@(-8192.,-228.,-8192.)
$vertices41=@{}
$streets41=[ordered]@{}
$groups41=[ordered]@{}
foreach ($lane41 in 'north','east','valley','spring','orchard') {
    $nodes41=$city41.paths[$lane41]
    $groups41[$lane41]=[ordered]@{edges=0;original_m=0.;walked_m=0.}
    for ($i41=1;$i41 -lt $nodes41.Count;$i41++) {
        $a41=$nodes41[$i41-1]
        $b41=$nodes41[$i41]
        $from41=Get-Cedar41Vertex $a41
        $to41=Get-Cedar41Vertex $b41
        $vertices41[$from41]=$true
        $vertices41[$to41]=$true
        $key41=Get-Cedar41Pair $from41 $to41
        if ($streets41.Contains($key41)) {continue}
        $streets41[$key41]=[ordered]@{
            lane=$lane41;edge=$i41;from=$a41;to=$b41;original_m=Measure-Cedar41Leg $a41 $b41
            forward=0;backward=0;walked_m=[double]::PositiveInfinity;first_row=0;last_row=0
        }
    }
}
$row41=0
$idx41=-1
$name41=''
$end41=$offset41
$odo41=0.
$sum41=0.
$polyline41=0.
$maxFloor41=0.
$loops41=0
$both41=0
$startNode41=''
$on41=''
foreach ($sample41 in $trace41) {
    $row41++
    if ($sample41.区段 -ne $name41) {
        if ($idx41 -ge 0 -and ((Measure-Cedar41Leg $end41 $leg41.end) -gt .004 -or [math]::Abs($odo41-$leg41.meters) -gt .002)) {throw "区段末点与计步不符 $name41"}
        $sum41+=$odo41
        $odo41=0.
        $idx41++
        $leg41=$check41.movement.legs[$idx41]
        $name41=$sample41.区段
        if ($name41 -ne $leg41.name -or (Measure-Cedar41Leg $end41 $leg41.origin) -gt .004) {throw "区段断开 $name41"}
        if ((Measure-Cedar41Leg $leg41.end $offset41) -lt .004) {$loops41++}
        $startNode41=''
        $on41=Get-Cedar41Vertex @(($end41[0]-$offset41[0]),($end41[1]-$offset41[1]),($end41[2]-$offset41[2]))
        if ($vertices41.ContainsKey($on41)) {$startNode41=$on41;$originM41=0.;$originLine41=$row41-1}
    }
    $pos41=@([double]$sample41.岛内X,[double]$sample41.岛内Y,[double]$sample41.岛内Z)
    $nextM41=[double]$sample41.本段累计米
    $distance41=Measure-Cedar41Leg $pos41 $end41
    $height41=[math]::Abs($pos41[1]-[double]$sample41.向下物理射线Y)
    if (-not [double]::IsFinite($distance41+$height41+$nextM41) -or $nextM41 -le $odo41 -or $height41 -gt .014 -or
        $distance41 -gt 15.25 -or [math]::Abs(($nextM41-$odo41)-$distance41) -gt .1) {throw "采样不连续或无落脚面 $row41"}
    $maxFloor41=[math]::Max($maxFloor41,$height41)
    $polyline41+=$distance41
    $odo41=$nextM41
    $end41=$pos41
    $on41=Get-Cedar41Vertex @(($pos41[0]-$offset41[0]),($pos41[1]-$offset41[1]),($pos41[2]-$offset41[2]))
    if (-not $vertices41.ContainsKey($on41)) {continue}
    $key41=Get-Cedar41Pair $startNode41 $on41
    if ($startNode41 -and $streets41.Contains($key41)) {
        $edge41=$streets41[$key41]
        $step41=$odo41-$originM41
        if ([math]::Abs($step41-$edge41.original_m) -gt .15) {throw "边长异常 $key41"}
        if ((Get-Cedar41Vertex $edge41.from) -eq $startNode41) {$edge41.forward++} else {$edge41.backward++}
        if ($step41 -lt $edge41.walked_m) {
            $edge41.walked_m=$step41
            $edge41.first_row=$originLine41
            $edge41.last_row=$row41
        }
    }
    $startNode41=$on41
    $originM41=$odo41
    $originLine41=$row41
}
$sum41+=$odo41
if ((Measure-Cedar41Leg $end41 $offset41) -gt .004 -or [math]::Abs($odo41-$leg41.meters) -gt .002 -or
    $idx41+1 -ne 10 -or $loops41 -ne 8 -or $row41 -ne $check41.movement.samples -or [math]::Abs($sum41-$check41.movement.meters) -gt .01 -or
    [math]::Abs($sum41-$polyline41) -gt .5) {throw '总里程、末点、采样数或回程次数不符'}
$original41=0.
$measured41=0.
foreach ($item41 in $streets41.Values) {
    if (-not [double]::IsFinite($item41.walked_m) -or ($item41.forward+$item41.backward) -lt 1) {throw "未在采样中找到 $($item41.lane) 第 $($item41.edge) 边"}
    if ($item41.forward -and $item41.backward) {$both41++}
    $item41.walked_m=[math]::Round($item41.walked_m,4)
    $group41=$groups41[$item41.lane]
    $group41.edges++
    $group41.original_m+=$item41.original_m
    $group41.walked_m+=$item41.walked_m
    $original41+=$item41.original_m
    $measured41+=$item41.walked_m
}
if ($streets41.Count -ne 68 -or $both41 -ne 68 -or $both41 -ne $check41.movement.both -or $measured41 -lt 6000 -or [math]::Abs($measured41-$original41) -gt .5 -or
    [math]::Abs($measured41-$check41.movement.unique) -gt .01) {throw '逐边计步无法复现五线去重结果'}
$report41=[ordered]@{
    method='原五线 XYZ 顶点按毫米匹配采样。相邻端点的计步差以较短一次计入，首末行按不含表头的采样序号。市内引道、街坊、庭院和跟拍不计。'
    samples=$row41;legs=$idx41+1;loops=$loops41;max_floor_error_m=[math]::Round($maxFloor41,5)
    odometer_m=[math]::Round($sum41,4);polyline_m=[math]::Round($polyline41,4);unique_edges=$streets41.Count
    edges_in_both_directions=$both41;original_m=$original41;from_samples_m=[math]::Round($measured41,4)
    engine_m=$check41.movement.unique;by_lane=$groups41;records=@($streets41.Values)
}
ConvertTo-Json -InputObject $report41 -Depth 9
