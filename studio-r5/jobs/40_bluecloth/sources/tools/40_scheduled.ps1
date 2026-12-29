# 供总控独占的实绘入口。默认只准备隔离副本，显式排期后才运行图形程序。
param(
    [switch]$Scheduled,
    [switch]$Guest,
    [switch]$Approved,
    [string]$StageName,
    [ValidateRange(120,36000)][int]$Frames=240
)
. (Join-Path $PSScriptRoot '40_env.ps1')
if ($StageName) {
    if ($StageName -notmatch '^check_[0-9a-f]{32}$') { throw '只能指定本组预备副本名称' }
    $stage40 = Join-Path $Scratch40 $StageName
    if (![IO.File]::Exists((Join-Path $stage40 'project\project.godot'))) { throw '未找到本组预备副本' }
} else {
    $stage40 = New-BlueclothTestCopy
}
Write-Host ('40 本组复测副本 ' + $stage40.Substring($Owner40.Length+1))
if (!$Scheduled) {
    Write-Host '只完成隔离准备。图形运行和实绘计时仍由总控排期。'
    return
}
if ($Guest -and $Approved) { throw '带获准角色的对照请使用实绘模式' }
if ($Approved -and ![IO.File]::Exists((Join-Path $stage40 'project\tests\40_approved\40_subject.tscn'))) { throw '本次没有提供获准人物，不能取人物样本' }
$program40 = Get-BlueclothPortableGodot
$args40 = @('--path',(Join-Path $stage40 'project'),'--rendering-driver','opengl3','--log-file',(Join-Path $stage40 '40_gl.log'))
if ($Guest) {
    $args40 += @('--','--guest')
} else {
    $args40 += @('--script','res://tests/40_capture.gd','--','--scheduled40',("--frames40="+$Frames))
    if ($Approved) { $args40+='--approved40' }
}
& $program40 @args40
if ($LASTEXITCODE -ne 0) { throw "图形程序中止 $LASTEXITCODE" }
if (Select-String -LiteralPath (Join-Path $stage40 '40_gl.log') -Pattern 'SHADER ERROR:|SCRIPT ERROR:|^ERROR:|^FATAL:' -Quiet) { throw '图形日志存在异常，须复核本次输出' }
if (!$Guest) {
    if (!(Select-String -LiteralPath (Join-Path $stage40 '40_gl.log') -Pattern '排期实绘，需人工复核.*缺陷 \[\]' -Quiet)) { throw '图形进程未完成全部机位' }
    $session40 = Get-ChildItem -LiteralPath (Join-Path $stage40 'proof\40_captures') -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $photos40 = Get-Content -LiteralPath (Join-Path $session40.FullName '40_capture.json') -Encoding UTF8 -Raw | ConvertFrom-Json
    $expected40 = if ($Approved) { 85 } else { 79 }
    if ($photos40.机位.Count -ne $expected40 -or $photos40.缺陷.Count -gt 0) { throw '请检查缺失的机位' }
    foreach ($item in $photos40.机位) {
        $file40 = [string]$item.实绘.图
        if ($file40 -notmatch '^40_[^\\/:\x00]+\.png$') { throw '图像文件名异常' }
        $actual40 = Get-FileHash -LiteralPath (Join-Path $session40.FullName $file40) -Algorithm SHA256
        if ($actual40.Hash -ne $item.实绘.sha256) { throw "截图校验异常 $file40" }
    }
    $times40 = @(Import-Csv -LiteralPath (Join-Path $session40.FullName '40_frametimes.csv') -Encoding UTF8)
    if ($times40.Count -ne 4*$Frames) { throw '多灯帧时采样不完整' }
    Write-Host ('40 截帧摘要已复核，请复视 ' + $session40.FullName.Substring($Owner40.Length+1))
}
Write-Host '40 图形进程已结束。须在本次复测副本中逐张复核，保留原始日志与计时。'
