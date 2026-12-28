param(
    [ValidatePattern('^[a-z0-9_]{0,32}$')][string]$Tag='',
    [string]$Engine=''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '19_files.ps1')
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (Test-Path -LiteralPath (Join-Path $root 'ready.json')) {throw '固定版请先还原到本组空目录'}
$folder = 'proof/R5.19.1'
$suffix = if ($Tag) {"_$Tag"} else {''}
$record = "$folder/19_runs$suffix.json"
$modes = Get-KilnModes
foreach ($name in @($record)+@($modes | ForEach-Object {"$folder/19_$_$suffix.log"})) {
    if (Test-Path -LiteralPath (Join-Path $root $name)) {throw "已有记录 $name，请指定新的 -Tag 保留证据"}
}
$sources = @(Get-KilnProject $root)
$sourceDigest = Get-KilnSetDigest $sources
$tools = @('19_verify.ps1','19_run.ps1','19_files.ps1') | ForEach-Object {Get-KilnEntry $root "sources/$_"}
$toolDigest = Get-KilnSetDigest $tools
$runs = @()
$build = ''
foreach ($name in $modes) {
    if ((Get-KilnSetDigest @(Get-KilnProject $root)) -cne $sourceDigest) { throw "运行期间工程发生变化，停止 $name" }
    Write-Output "独立轻测 $($runs.Count+1)/$($modes.Count) · $name"
    $watch = [Diagnostics.Stopwatch]::StartNew()
    & (Join-Path $PSScriptRoot '19_run.ps1') -Mode $name -Tag $Tag -Engine $Engine -Brief
    if (!$?) { throw "引擎或核验失败 $name · 退出 $LASTEXITCODE" }
    $watch.Stop()
    $log = "$folder/19_$name$suffix.log"
    $data = [IO.File]::ReadAllText((Join-Path $root $log))
    $marker = Get-KilnMarker $name
    if ($data -cnotmatch '(?m)^Godot Engine v([A-Za-z0-9._-]+) - ') {throw "未记引擎版本 $name"}
    if (!$build) {$build = $Matches[1]}
    if ($build -cne $Matches[1]) {throw "引擎版本变化 $name"}
    if ($data.TrimEnd() -cnotmatch "(?:^|\n)$marker(?: · [^\r\n]+)?$") {throw "未收到 $name 尾标"}
    $runs += [ordered]@{mode=$name;status='passed';marker=$marker;exit_code=0;wall_ms=$watch.ElapsedMilliseconds;log=(Get-KilnEntry $root $log)}
}
$toolsAfter = @($tools | ForEach-Object { Get-KilnEntry $root $_.path })
if ((Get-KilnSetDigest @(Get-KilnProject $root)) -cne $sourceDigest -or (Get-KilnSetDigest $toolsAfter) -cne $toolDigest) {
    throw '运行期间源码或启动器有改动，暂停写入'
}
Write-KilnNewJson (Join-Path $root $record) ([ordered]@{
    contract='GT-D1.0';owner='19_emberkiln';version='R5.19.1';engine=$build;pwsh=$PSVersionTable.PSVersion.ToString()
    scope='串行无窗口。wall_ms 含启动和收尾，不表示游戏帧时间。';project_files=$sources.Count;project_sha256=$sourceDigest
    launcher_sha256=$toolDigest;launcher=$tools;tests=$runs
})
Write-Output "轻测完成 $($runs.Count) 项 · 工程 $($sources.Count) 文件 · $sourceDigest"
