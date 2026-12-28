param([ValidatePattern('^[a-z0-9_]{0,32}$')][string]$Tag='')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '19_files.ps1')
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$utf8 = [Text.UTF8Encoding]::new($false,$true)
$suffix = if ($Tag) {"_$Tag"} else {''}
$report = [IO.File]::ReadAllText((Join-Path $root "proof/R5.19.1/19_runs$suffix.json"),$utf8) | ConvertFrom-Json
if ($report.owner -cne '19_emberkiln' -or $report.contract -cne 'GT-D1.0' -or $report.version -cne 'R5.19.1') {throw '批次不符'}
$entries = @(Get-KilnProject $root)
$digest = Get-KilnSetDigest $entries
if ($digest -cne $report.project_sha256 -or $entries.Count -ne $report.project_files) { throw '当前工程与见证工程不一致' }
$launcher = @('19_verify.ps1','19_run.ps1','19_files.ps1') | ForEach-Object {Get-KilnEntry $root "sources/$_"}
if ((Get-KilnSetDigest $launcher) -cne $report.launcher_sha256) {throw '批量复核或启动器有变'}
$modes = Get-KilnModes
$logText = @{}
if ($report.tests.Count -ne $modes.Count) {throw '检查项目数量不符'}
foreach ($test in $report.tests) {
    $mode = $test.mode
    $marker = Get-KilnMarker $mode
    if ($mode -cnotin $modes -or $logText.ContainsKey($mode) -or $test.marker -cne $marker -or $test.status -cne 'passed' -or $test.exit_code -ne 0) {throw "无效测试项 $mode"}
    $log = "proof/R5.19.1/19_$mode$suffix.log"
    $entry = Get-KilnEntry $root $log
    if ($log -cne $test.log.path -or $entry.bytes -ne $test.log.bytes -or $entry.sha256 -cne $test.log.sha256) {throw "记录变动 $log"}
    $text = [IO.File]::ReadAllText((Join-Path $root $log),$utf8)
    if (!$text.StartsWith("Godot Engine v$($report.engine) - ") -or $text.TrimEnd() -cnotmatch "(?:^|\n)$marker(?: · [^\r\n]+)?$" -or
            $text -match '(?m)^\s*(?:WARNING:|ERROR:|SCRIPT ERROR:|未通过)|[A-Za-z]:[\\/](?!/)|试(玩槽|玩档) [1-9]') {throw "异常引擎记录 $log"}
    $logText[$mode]=$text
}
$directory = 'project/districts/glass_deep/19_emberkiln/'
$refs = 0
$fixture = 0
$portable = 0
$scripts = 0
$shaders = 0
$scenes = 0
foreach ($entry in $entries) {
    $rel = $entry.path
    $file = Join-Path $root $rel
    $body = [IO.File]::ReadAllText($file,$utf8)
    if ($rel -ceq 'project/tests/19_lamp_v1/19_fire_1.json') {
        if ($entry.bytes -ne 322 -or $entry.sha256 -cne 'a0022741e3ca056e02e4a24d94bbf10c18aa14ca1f1e643915029d1734ccacad') {throw '只读样本变动'}
        $fixture++
        continue
    }
    if ($body -match '(?m)^\s*(class_name\b|\[autoload\])|user://|[A-Za-z]:[\\/](?!/)|[\\/]Users[\\/]|(?:https?|file)://|OS\.(?:execute|shell_open|create_process)|\b(?:HTTPRequest|HTTPClient|WebSocketPeer)\b') {throw "意外依赖 $rel"}
    if ($rel.EndsWith('.gd')) {$scripts++}
    if ($rel.EndsWith('.gdshader')) {$shaders++}
    if ($rel.EndsWith('.tscn')) {$scenes++}
    if ($rel.StartsWith($directory)) {
        $portable++
        if ($body -match 'res://(?!districts/glass_deep/19_emberkiln/)|(?:Camera3D|WorldEnvironment|FileAccess|DirAccess|ProjectSettings|InputMap|AudioServer|Input\.|func _input\()') {throw "分区越权依赖 $rel"}
    }
    foreach ($literal in [regex]::Matches($body,'["''](?<ref>[^"''\r\n]+\.(?:gd|gdshader|tscn|tres|res|png|glb|wav|ogg))["'']')) {
        $ref = $literal.Groups['ref'].Value
        if ($ref.StartsWith('res://')) {
            $target = 'project/'+$ref.Substring(6)
        } else {
            $target = $rel.Substring(0,$rel.LastIndexOf('/')+1)+$ref
        }
        if ($target -cnotin $entries.path) {throw "找不到引用 $rel → $target"}
        $refs++
    }
}
if ($fixture -ne 1 -or $scenes -ne 2 -or $shaders -ne 2 -or $refs -lt 60) {throw "样本、场景、着色器或引用数量异常 $fixture $scenes $shaders $refs"}
$id = [regex]::Matches($logText.audio,'(?m)^PCM .+ \| ([0-9a-f]{64})\r?$') | ForEach-Object {$_.Groups[1].Value}
$sounds = @($id | Sort-Object -Unique).Count
if ($sounds -ne 17) {throw "合成音源去重不符 $sounds"}
if ($logText.walk -notmatch '剔除反走段 (\d+)，去重 ([0-9.]+) m' -or [double]$Matches[2] -lt 6000) {throw '去重里程不足'}
$distance = $Matches[2]
if ($logText.roads -notmatch '互斥下限 ([0-9.]+) m' -or [double]$Matches[1] -lt 6000) {throw '三路外段不满六公里'}
$lower = $Matches[1]
foreach ($id in 'D18_19','D19_20','D19_24') {
    if ($logText.world -notmatch "$id 故障注入 .+ΔY=" -or $logText.verify -notmatch "$id 返归灯" -or $logText.roads -notmatch "$id · 挡板内距 10 m，宿主开口往返 \d+ 步，最近保留 [0-9.]+ m，重闭") {throw "缺边口复测 $id"}
}
if ($logText.tour -notmatch 'seen=4095，已读 12/12' -or $logText.objects -notmatch '独立器形 12，器釉实例 24' -or
        $logText.objects -notmatch '入门 7，出门 7' -or $logText.books -notmatch '取盅请求 120 次，成功 1' -or $logText.verify -notmatch '缺字段 /elapsed' -or
        $logText.books -notmatch '双坏册首尾摘要一致 true' -or $logText.replay -notmatch '19_CONTACT_PENDING') {throw '缺失交互、损档、接触待验或去重证据'}
Write-Output "GT-D1.0 19_emberkiln R5.19.1 · Godot $($report.engine) · PowerShell $($report.pwsh)"
Write-Output "工程 $($entries.Count) 项，分区 $portable 项，脚本 $scripts，场景 $scenes，着色器 $shaders，配置 1，只读旧册 $fixture"
Write-Output "资源字面引用 $refs 处，缺失 0，模块未引用演示层，未发现共享自动加载、外部路径或全局类名"
Write-Output "串行 $($logText.Count) 项的退出码、尾标、文件长度和摘要一致，正式日志无引擎报错或警告"
Write-Output "接缝三口双向，主支路去重 $distance 米，互斥外段 $lower 米，PCM 内容去重 $sounds 段"
Write-Output "工程 SHA-256 $digest"
Write-Output "启动脚本组 SHA-256 $($report.launcher_sha256)"
Write-Output '19_AUDIT_OK'
