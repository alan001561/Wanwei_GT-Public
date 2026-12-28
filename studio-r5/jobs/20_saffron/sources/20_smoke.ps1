# 在本组制作根串行复核，不启动编辑器、不导入、不渲染。原始记录仅写 lab。
[CmdletBinding()]
param(
    [switch]$StaticOnly,
    [string]$Godot = '',
    [switch]$FlowerLamp,
    [switch]$District,
    [switch]$Survey,
    [switch]$Restart,
    [switch]$Stage
)
$ErrorActionPreference = 'Stop'
$base = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if ($Stage) {
    if (-not (Test-Path -LiteralPath (Join-Path $base 'R5_START.md') -PathType Leaf)) {
        throw '已在独立版内时直接运行即可。'
    }
    $base = Join-Path $base 'handoff/R5.20.1'
    if (Test-Path -LiteralPath (Join-Path $base 'ready.json')) { throw '固定版已封存，请在制作根或独立复测副本运行。' }
}
$project = Join-Path $base 'project'
$root = [System.IO.Path]::GetFullPath($project) + [System.IO.Path]::DirectorySeparatorChar
if (-not (Test-Path -LiteralPath (Join-Path $project 'districts/glass_deep/20_saffron/module.tscn') -PathType Leaf) -or
    -not (Test-Path -LiteralPath (Join-Path $base 'sources/20_build.mjs') -PathType Leaf)) {
    throw '本组制作根或独立交件不完整。'
}
if (@($FlowerLamp,$District,$Survey,$Restart | Where-Object { $_.IsPresent }).Count -gt 1) { throw '请逐项串行复测。' }
function Test-SaffronEntry {
    $main = Get-Content -LiteralPath (Join-Path $project 'project.godot') -Raw -Encoding UTF8
    if ($main -notmatch '(?m)^run/main_scene="res://demo/20_saffron_demo\.tscn"\s*$') {
        throw '主场景入口与既有委托不符。'
    }
    $entry = Get-Content -LiteralPath (Join-Path $project 'demo/20_saffron_demo.tscn') -Raw -Encoding UTF8
    if ($entry -notmatch 'path="res://demo/20_demo\.gd" id="1_demo"' -or $entry -notmatch 'script = ExtResource\("1_demo"\)') {
        throw '主场景没有挂接 20_demo.gd。'
    }
    $count = 0
    $bad = @()
    foreach ($directory in @('demo','districts/glass_deep/20_saffron','tests')) {
        $files = Get-ChildItem -LiteralPath (Join-Path $project $directory) -File |
            Where-Object { $_.Extension -in @('.tscn','.gd') }
        foreach ($file in $files) {
            $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
            foreach ($match in [regex]::Matches($text,'(?:path=|preload\(|load\(|extends\s+)"([^"]+)"')) {
                $resource = $match.Groups[1].Value
                $resolved = if ($resource.StartsWith('res://')) {
                    [System.IO.Path]::GetFullPath((Join-Path $project $resource.Substring(6)))
                } else {
                    [System.IO.Path]::GetFullPath((Join-Path $file.DirectoryName $resource))
                }
                $count++
                if (-not $resolved.StartsWith($root,[StringComparison]::OrdinalIgnoreCase) -or
                    -not (Test-Path -LiteralPath $resolved -PathType Leaf)) {
                    $bad += "$($file.Name) -> $resource"
                }
            }
        }
    }
    foreach ($name in @('20_saffron_index.json','20_saffron_mesh_volumes.json','20_saffron_sound_volumes.json','20_saffron_sound.json')) {
        $full = Join-Path $project "districts/glass_deep/20_saffron/$name"
        if (-not (Test-Path -LiteralPath $full -PathType Leaf) -or (Get-Item -LiteralPath $full).Length -le 0) {
            $bad += $name
        }
    }
    $partCount = 0
    foreach ($stem in @('20_saffron_mesh','20_saffron_sound')) {
        $path = Join-Path $project 'districts/glass_deep/20_saffron'
        $manifest = Join-Path $path "${stem}_volumes.json"
        if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) { continue }
        $set = Get-Content -Encoding UTF8 -Raw -LiteralPath $manifest | ConvertFrom-Json
        $stream = [System.Security.Cryptography.IncrementalHash]::CreateHash([System.Security.Cryptography.HashAlgorithmName]::SHA256)
        try {
            $size = 0
            if ($set.stream -cne $stem -or $set.span -ne 1MB -or $set.parts.Count -lt 1) { $bad += $stem }
            for ($i=0; $i -lt $set.parts.Count; $i++) {
                $part = $set.parts[$i]
                $expected = if ($i -eq 0) { "$stem.bin" } else { "${stem}_{0:00}.bin" -f ($i+1) }
                $source = Join-Path $path $expected
                if ($part.path -cne $expected -or $part.offset -ne $size -or
                    -not (Test-Path -LiteralPath $source -PathType Leaf) -or
                    (Get-Item -LiteralPath $source).Length -ne $part.bytes -or
                    (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $part.sha256) {
                    $bad += $expected
                    continue
                }
                $stream.AppendData([System.IO.File]::ReadAllBytes($source))
                $size += $part.bytes
                $partCount++
            }
            if ($size -ne $set.bytes -or [Convert]::ToHexString($stream.GetHashAndReset()) -ne $set.sha256) { $bad += "$stem 重组" }
        } finally { $stream.Dispose() }
    }
    if ($District) {
        foreach ($item in @('project/tests/20_district.gd','project/demo/20_trails.gd')) {
            if (-not (Test-Path -LiteralPath (Join-Path $base $item) -PathType Leaf)) { $bad += $item }
        }
    }
    if ($FlowerLamp) {
        foreach ($item in @('sources/mothers/20_botany.json','project/tests/20_flower_lamp.gd')) {
            if (-not (Test-Path -LiteralPath (Join-Path $base $item) -PathType Leaf)) { $bad += $item }
        }
    }
    if ($bad.Count -gt 0) {
        throw ('缺少本区依赖或有越界引用 ' + ($bad -join '，'))
    }
    Write-Output "20_saffron 主场景挂接正常，$count 处静态资源引用，4 份索引和 $partCount 个实卷校验完成。"
}
function Invoke-SaffronCheck {
    param([string]$Phase,[string[]]$Extra,[string]$Sentinel)
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
    if ($Stage) { $Phase = "r5_$Phase" }
    $log = Join-Path $Lab20 "20_${Phase}_$stamp.log"
    $stream = Join-Path $Lab20 "20_${Phase}_$stamp.txt"
    & $Godot20 --headless --path $project --log-file $log @Extra 2>&1 |
        Tee-Object -FilePath $stream
    $code = $LASTEXITCODE
    $text = Get-Content -Encoding UTF8 -LiteralPath $stream -Raw
    if (Test-Path -LiteralPath $log) {
        $text += "`n" + (Get-Content -Encoding UTF8 -LiteralPath $log -Raw)
    }
    if ($code -ne 0 -or $text -match '(?im)^\s*(?:SCRIPT ERROR|ERROR|FATAL|WARNING):|未通过 ·' -or $text -notmatch $Sentinel) {
        throw "$Phase 未通过，退出码 $code。请核对 lab 中本次输出。"
    }
}
Test-SaffronEntry
if ($StaticOnly) { return }
# 不在内存紧张时启动新的游戏进程。只读检查仍可单独运行。
$freeBytes = 0
if (Get-Command -Name node -ErrorAction SilentlyContinue) {
    $freeBytes = [long](& node -e "console.log(require('node:os').freemem())")
} else {
    try { $freeBytes = 1024L * (Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).FreePhysicalMemory }
    catch { Write-Warning '未能取得可用内存，仅做静态核验。' }
}
$drive = Get-PSDrive -Name C
if ($freeBytes -lt 1GB -or $drive.Free -lt 110GB) {
    Write-Warning '当前资源紧张，仅完成静态检查。没有启动引擎。'
    return
}
$initial = Get-Location
$vars = @('TEMP','TMP','APPDATA','LOCALAPPDATA','USERPROFILE','BLENDER_USER_RESOURCES','PYTHONDONTWRITEBYTECODE')
$keep = @{}
foreach ($key in $vars) { $keep[$key] = [Environment]::GetEnvironmentVariable($key,'Process') }
$oldConsole = [Console]::OutputEncoding
try {
    . (Join-Path $PSScriptRoot '20_local.ps1')
    if ($Godot) { $Godot20 = (Resolve-Path -LiteralPath $Godot).Path }
    if (-not (Test-Path -LiteralPath $Godot20 -PathType Leaf)) { throw '未找到本机 Godot 控制台程序。' }
    if ($FlowerLamp) {
        Invoke-SaffronCheck -Phase 'flower_lamp' -Extra @('--script','res://tests/20_flower_lamp.gd','--fixed-fps','60','--quit-after','600') -Sentinel '(?s)20_saffron 花灯专项完成.*20_saffron 验证结束 · 断言 [1-9][0-9]+，失败 0(?:\r?\n|$)'
        Write-Output '20_saffron 番红花与拢焰灯专项复核通过。'
        return
    }
    if ($District) {
        Invoke-SaffronCheck -Phase 'district' -Extra @('--script','res://tests/20_district.gd','--fixed-fps','60','--quit-after','3600') -Sentinel '(?s)20_saffron 全区复核完成.*20_saffron 验证结束 · 断言 [1-9][0-9]+，失败 0(?:\r?\n|$)'
        Write-Output '20_saffron 商道、市集、双关与归灯串行复核通过。'
        return
    }
    if ($Survey) {
        Invoke-SaffronCheck -Phase 'capture_guard' -Extra @('--script','res://tests/20_capture.gd','--quit-after','12') -Sentinel '20_saffron 采证入口只读检查，未运行真绘'
        Invoke-SaffronCheck -Phase 'survey' -Extra @('--script','res://tests/20_survey.gd','--fixed-fps','60','--quit-after','900') -Sentinel '(?s)20_saffron 取景复核完成.*20_saffron 验证结束 · 断言 [1-9][0-9]+，失败 0(?:\r?\n|$)'
        Write-Output '20_saffron 空间、镜头和同机位参数复核通过。'
        return
    }
    if ($Restart) {
        $ticket = [Guid]::NewGuid().ToString('N')
        $trial = @('--script','res://tests/20_restart.gd','--fixed-fps','60','--quit-after','900','--',$ticket)
        Invoke-SaffronCheck -Phase 'exit' -Extra ($trial+@('save')) -Sentinel '20_saffron 首进程归灯退出完成'
        Invoke-SaffronCheck -Phase 'reenter' -Extra ($trial+@('load')) -Sentinel '(?s)20_saffron 新进程读回完成.*20_saffron 验证结束 · 断言 [1-9][0-9]+，失败 0(?:\r?\n|$)'
        Write-Output '20_saffron 两进程归灯退出、重启读档及测试槽回收通过。'
        return
    }
    Invoke-SaffronCheck -Phase 'guest' -Extra @('--quit-after','12','--','--guest') -Sentinel '20_saffron 独立试玩已就绪'
    Invoke-SaffronCheck -Phase 'verify' -Extra @('--script','res://tests/verify.gd','--quit-after','1200') -Sentinel '20_saffron 验证结束 · 断言 [1-9][0-9]+，失败 0'
    Write-Output '20_saffron 串行无窗口入口与交互复核通过。'
} finally {
    foreach ($key in $vars) { [Environment]::SetEnvironmentVariable($key,$keep[$key],'Process') }
    [Console]::OutputEncoding = $oldConsole
    Set-Location -LiteralPath $initial.Path
}
