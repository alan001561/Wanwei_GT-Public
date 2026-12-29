# 本次交接的只读复核。无需编辑器、引擎或已有 scratch。
$ErrorActionPreference = 'Stop'
$job41 = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$proof41 = Join-Path $job41 'proof/41_entry_r5'
function Read-Cedar41Record {
    param([string]$File)
    Get-Content -LiteralPath (Join-Path $proof41 $File) -Encoding UTF8 -Raw | ConvertFrom-Json -Depth 24
}
function Measure-Cedar41Distance {
    param($From, $To)
    $d = 0.0
    foreach ($axis in 0..2) { $d += [math]::Pow([double]$From[$axis] - [double]$To[$axis],2) }
    [math]::Sqrt($d)
}
$entries41 = Import-Csv -LiteralPath (Join-Path $proof41 '41_文件核对.csv') -Encoding UTF8
$seen41 = @{}
$history41 = 0
foreach ($entry41 in $entries41) {
    $rel41 = $entry41.path
    if ($rel41 -notmatch '^(project/|sources/|licenses/|proof/|R5_[^/]+\.md$)' -or $rel41 -match '\\|:|(^|/)\.\.(/|$)' -or $seen41.ContainsKey($rel41)) {
        throw "相对路径异常或重复 $rel41"
    }
    $seen41[$rel41] = $true
    $f41 = Get-Item -LiteralPath (Join-Path $job41 $rel41) -ErrorAction SilentlyContinue
    if (-not $f41 -or $f41.Length -ne [long]$entry41.bytes -or (Get-FileHash -LiteralPath $f41.FullName -Algorithm SHA256).Hash -ne $entry41.sha256) {
        $f41 = Get-Item -LiteralPath (Join-Path $job41 "proof/41_entry_history/$rel41.txt")
        if ($f41.Length -ne [long]$entry41.bytes -or (Get-FileHash -LiteralPath $f41.FullName -Algorithm SHA256).Hash -ne $entry41.sha256) {
            throw "历史留档与原摘要不同 $rel41"
        }
        $history41++
    }
}
Write-Output "历史核对中 $history41 件取自本组封存文本，余项与原件一致。"
foreach ($needed41 in @('project/project.godot','project/tests/verify.gd','R5_HANDOFF.md','proof/41_entry_r5/41_入口复验.json')) {
    if (-not $seen41.ContainsKey($needed41)) { throw "缺少记录 $needed41" }
}
$runs41 = Read-Cedar41Record '41_进程.json'
if (($runs41.test -join ',') -ne 'boot,guest,verify,exit,reopen,reframe') { throw '运行项顺序或数量异常' }
foreach ($run41 in $runs41) {
    $log41 = Get-Content -LiteralPath (Join-Path $proof41 "41_$($run41.test).log") -Raw -Encoding UTF8
    if ($run41.exit -ne 0 -or -not $run41.found -or -not $run41.clean -or -not $log41.Contains($run41.marker) -or
        $log41 -match '(?im)^\s*(?:SCRIPT ERROR|ERROR|USER ERROR|FATAL|WARNING)\s*:') { throw "进程复核失败 $($run41.test)" }
}
$summary41 = Read-Cedar41Record '41_入口复验.json'
$m41 = $summary41.movement
$trace41 = Import-Csv -LiteralPath (Join-Path $proof41 '41_走线.csv') -Encoding UTF8
$last41 = ''
$index41 = 0
$sum41 = 0.0
$max41 = 0.0
$part41 = 0.0
$sampled41 = 0.0
$lastEnd41 = $null
foreach ($q41 in $trace41) {
    if ($last41 -ne $q41.区段) {
        $leg41 = $m41.legs[$index41++]
        if ($leg41.name -ne $q41.区段 -or ($null -ne $lastEnd41 -and (Measure-Cedar41Distance $lastEnd41 $leg41.origin) -gt .004)) {
            throw '区段次序或落点不连续'
        }
        $at41 = $leg41.origin
        $last41 = $leg41.name
        $sum41 += $part41
        $part41 = 0.0
    }
    $vec41 = @([double]$q41.岛内X,[double]$q41.岛内Y,[double]$q41.岛内Z)
    $sampled41 += Measure-Cedar41Distance $at41 $vec41
    $max41 = [math]::Max($max41,[math]::Abs($vec41[1]-[double]$q41.向下物理射线Y))
    if ([double]$q41.本段累计米 -le $part41) { throw "计步器未前进 $last41" }
    $part41 = [double]$q41.本段累计米
    $lastEnd41 = $vec41
    $at41 = $vec41
}
$sum41 += $part41
if ($trace41.Count -ne $m41.samples -or $index41 -ne $m41.legs.Count -or $max41 -gt .014 -or
    [math]::Abs($sum41-$m41.meters) -gt .01 -or [math]::Abs($sampled41-$sum41) -gt .5 -or
    (Measure-Cedar41Distance $lastEnd41 $m41.legs[0].origin) -gt .004) { throw '里程、落点或地面射线不一致' }
$city41 = Get-Content -LiteralPath (Join-Path $job41 'project/districts/glass_deep/41_cedarpiazza/41_city.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$original41 = 0.0
$edges41 = @{}
foreach ($lane41 in $city41.paths.psobject.Properties) {
    $points41 = $lane41.Value
    for ($i41=1; $i41 -lt $points41.Count; $i41++) {
        $a41 = $points41[$i41-1]
        $b41 = $points41[$i41]
        $key41 = (@(($a41 -join ','),($b41 -join ',')) | Sort-Object) -join '|'
        if ($edges41.ContainsKey($key41)) { continue }
        $edges41[$key41] = $true
        $original41 += Measure-Cedar41Distance $a41 $b41
    }
}
if ($edges41.Count -ne $m41.edges -or $m41.unique -lt 6000 -or [math]::Abs($original41-$m41.unique) -gt .5) { throw '五线去重核算失败' }
foreach ($h41 in -229,-229.5,-259,-261) {
    $atLayer41 = @($m41.landings | Where-Object { $_[2] -eq $h41 -and $_[3] -eq $h41 })
    if ($atLayer41.Count -lt 2) { throw "桥层证据缺失 $h41" }
}
$cameras41 = Read-Cedar41Record '41_机位.json'
$front41 = Read-Cedar41Record '41_前向视线.json'
$spans41 = Read-Cedar41Record '41_双向净空.json'
$poses41 = ($cameras41 | Measure-Object -Property tests -Sum).Sum
if ($summary41.errors.Count -ne 0 -or $summary41.mounted_masters.Count -ne 8 -or $summary41.interaction.stops.Count -ne 7 -or
    $poses41 -ne 3456 -or ($cameras41 | Measure-Object -Property faults -Sum).Sum -ne 0 -or $front41.Count -ne 24 -or
    $spans41.rays.Count -ne 360 -or $spans41.east_joint_m.Count -ne 9) { throw '机位、工序或实载母件复核失败' }
Write-Output "文件 $($entries41.Count) 份，六项进程记录一致。采样 $($trace41.Count) 处，区段 $index41 段。"
Write-Output ('计步 {0:F3} 米，采样折线 {1:F3} 米，地面最大高度差 {2:F4} 米。' -f $sum41,$sampled41,$max41)
Write-Output ('五线 {0} 边，原坐标折线 {1:F3} 米，行走去重 {2:F3} 米。' -f $edges41.Count,$original41,$m41.unique)
Write-Output "跟随机位 $poses41，前向 $($front41.Count)，桥区双向 $($spans41.rays.Count)。只读核对通过。"
