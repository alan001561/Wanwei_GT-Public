#requires -Version 7.2
param(
    [ValidatePattern('^[0-9a-zA-Z_-]{1,42}$')][string] $Label = ('_run_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')),
    [string] $Godot = ''
)
$ErrorActionPreference = 'Stop'
$job = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if ((Test-Path -LiteralPath (Join-Path $job 'ready.json')) -or !$Label) { throw '请从未封版的本组工作根使用新标签重跑。' }
$launcher = Join-Path $PSScriptRoot '23_local.ps1'
$report = Join-Path $job "proof/23_suite$Label.json"
if (Test-Path -LiteralPath $report) { throw '存在同名回读记录，请改用新标签。' }

function Get-HearthProofInputs {
    $dependencies = @('project/project.godot','sources/23_local.ps1','sources/23_suite.ps1')
    foreach ($folder in @('project/demo','project/districts/glass_deep/23_hearth','project/tests','sources/art')) {
        $dependencies += Get-ChildItem -LiteralPath (Join-Path $job $folder) -File |
            Where-Object { $_.Extension -in '.py','.tscn','.gd','.gdshader','.atlas23','.meshbin','.score23','.mix23' } |
            ForEach-Object { "$folder/$($_.Name)" }
    }
    foreach ($relative in ($dependencies | Sort-Object -CaseSensitive)) {
        $file = Get-Item -LiteralPath (Join-Path $job $relative)
        $stream = [IO.File]::Open($file.FullName,'Open','Read','Read')
        try {
            [ordered]@{path=$relative;bytes=$stream.Length;sha256=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)).ToLowerInvariant()}
        } finally { $stream.Dispose() }
    }
}

function Get-HearthCapacity {
    [GC]::Collect(2)
    $mem = [GC]::GetGCMemoryInfo()
    $drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($job))
    [ordered]@{
        disk_free_GiB=[Math]::Round($drive.AvailableFreeSpace/1GB,2)
        memory_free_estimate_MiB=[Math]::Floor(($mem.TotalAvailableMemoryBytes-$mem.MemoryLoadBytes)/1MB)
    }
}

# 正例同时检查退出码、引擎错误和用例自己的结束句。故障对照须有预期的定位与退出码。
$conditions = [ordered]@{
    check=@('Godot Engine v')
    guard=@('未拍摄　需总控实机排期')
    scene=@('路网轻检问题数 0','物理面 (-32.0, -228.0, 116.0)')
    demo=@('独立演示已就绪','headless | Dummy | 起点 (-32.0, -228.0, 116.0)')
    assets=@('同绕序三顶点配对 2696/2696','逐面检查 804690　反绕或退化 0','独立网格 11','引擎网格 244/244','异常 0')
    contacts=@('接触结果','挂灯 8','异常 0')
    sound=@('声音结果　唯一原声 11','异常 0　驱动 Dummy')
    input=@('菜单保席 4/4　关页打包 4/4　连按防重 4/4　失败 0')
    controls=@('不通 0　出生点到实际交互 59/59','操作结果','异常 0　模拟输入')
    panels=@('页次 39　控件 267　投递 48　异常 0')
    sample=@('同一相机跟随','23_hearth.seat 缺字段','错误 0　无窗口相机射线检查')
    pilgrim=@('按键采集 8/8　开宴留菜 8/8　存退 1　异常 0　本脚本通过')
    simmer=@('重启结果　1/5','百碗堂','案灯 12　公厨 255','异常 0　本阶段通过')
    feast=@('从磁盘续读　记录 1　阶段 simmer','火候 1.750','重启结果　2/5','异常 0　本阶段通过')
    pack=@('从磁盘续读　记录 2　阶段 feast','重启结果　3/5','异常 0　本阶段通过')
    share=@('从磁盘续读　记录 3　阶段 idle','打包 1　已留 0','重启结果　4/5','异常 0　本阶段通过')
    resume=@('从磁盘续读　记录 4　阶段 idle','打包 1　已留 1','重启结果　5/5','异常 0　本阶段通过')
    city=@('双向闭环 3/3　工作台 12/12　馈赠 8/8　开宴 8/8　席位 32/32　结束 1　本脚本通过','屋顶射线 24')
    west=@('旅图实走　D22_23','异常 0　抵达并存退')
    east=@('旅图实走　D23_24','异常 0　抵达并存退')
    north=@('旅图实走　D18_23','异常 0　抵达并存退')
    south=@('旅图实走　D23_28','异常 0　抵达并存退')
    views=@('实顶 24/24','通达蒸汽参照 3/3　日环参照 3/3','追踪 14016　交点 0','转身　11712 个角度　镜头与物理面相交 0','机位结果','异常 0')
    test=@('D22_23.samples[2].Y 偏移 1.000 毫米','23_hearth.seat 缺字段','回退首册、重复恢复、修复次册重读成功','双向外路去重 8444.359 米　共同轴向下限 7629.000 米','完成往返 4/4','本脚本通过')
    shortfall=@('23_测试返程阻挡','"D23_24": "未跑"','"D18_23": "未跑"','"D23_28": "未跑"','返回点与隔离档 未跑','双向外路去重 0.000 米　共同轴向下限 0.000 米','完成往返 0/4','失败或未完成')
}
$negative = @{guard=2;shortfall=1}
$tests = @()
foreach ($mode in $conditions.Keys) {
    $relative = "proof/logs/23_${mode}${Label}.log"
    if (Test-Path -LiteralPath (Join-Path $job $relative)) { throw "记录已存在 $relative" }
    $tests += [ordered]@{mode=$mode; log=$relative; outcome='未跑'; expected_exit=[int]$negative[$mode]; exit=$null; elapsed_ms=$null; sha256=$null; summary=$null}
}
$before = @(Get-HearthProofInputs)
$info = [ordered]@{owner='23_hearth';contract='GT-D1.0'; label=$Label; started=[DateTimeOffset]::Now.ToString('o'); engine='';shell=$PSVersionTable.PSVersion.ToString(); environment='单实例无窗口，测试档隔离，不导入、不渲染'; before=Get-HearthCapacity; inputs=$before; tests=$tests}
$failed = $false
$blockSeries = $false
$timer = [Diagnostics.Stopwatch]::StartNew()
foreach ($row in $tests) {
    $mode = $row.mode
    if ($blockSeries -and $mode -in @('feast','pack','share','resume')) {continue}
    $capacity = Get-HearthCapacity
    if ($capacity.disk_free_GiB -lt 1 -or $capacity.memory_free_estimate_MiB -lt 900) {
        $info.interruption = '可用资源不足，保留其余未跑项。'
        $failed = $true
        break
    }
    $settings = @{Mode=$mode; Label=$Label; Godot=$Godot}
    if ($mode -eq 'check') { $settings.Target='res://tests/23_capture.gd' }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $captured = & $launcher @settings
    $row.exit = $LASTEXITCODE
    $row.elapsed_ms = $watch.ElapsedMilliseconds
    $file = Join-Path $job $row.log
    $raw = [IO.File]::ReadAllText($file)
    $version = [regex]::Match($raw,'(?m)^Godot Engine v([^\s]+)').Groups[1].Value
    if ($info.engine -eq '') { $info.engine = $version }
    $row.sha256 = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
    $row.summary = ($raw.Trim() -split '\r?\n')[-1]
    $omitted = @($conditions[$mode] | Where-Object { !$raw.Contains($_) })
    if (!$version -or $version -ne $info.engine -or $row.exit -ne $row.expected_exit -or $omitted.Count -gt 0 -or
        $raw -match '(?im)SCRIPT ERROR:|^ERROR:|^SHADER ERROR:|Traceback |^FATAL:') {
        $row.outcome = '异常'
        $row.missing = $omitted
        $failed = $true
        if ($mode -in @('simmer','feast','pack','share')) { $blockSeries = $true }
        $captured | Write-Output
    } else {
        $row.outcome = if ($negative.ContainsKey($mode)) {'预期阻断'} elseif ($mode -eq 'check') {'仅解析'} else {'通过'}
    }
    Write-Output ('{0,-10} {1,-5} 退出 {2}  耗时 {3} 毫秒' -f $mode,$row.outcome,$row.exit,$row.elapsed_ms)
}
$after = @(Get-HearthProofInputs)
$info.inputs_unchanged = ($before | ConvertTo-Json -Compress) -ceq ($after | ConvertTo-Json -Compress)
$info.after = Get-HearthCapacity
$info.elapsed_ms = $timer.ElapsedMilliseconds
$info.finished = [DateTimeOffset]::Now.ToString('o')
$info.complete = $info.inputs_unchanged -and !$failed -and @($tests | Where-Object outcome -eq '未跑').Count -eq 0
if (!$info.inputs_unchanged) { throw '本组执行输入中途改变，停止写入，不认领结果。' }
$target = [IO.File]::Open($report,'CreateNew','Write','None')
try {
    $bytes = [Text.Encoding]::UTF8.GetBytes(($info | ConvertTo-Json -Depth 12)+"`n")
    $target.Write($bytes,0,$bytes.Length)
} finally { $target.Dispose() }
Write-Output "23 测试记录 proof/23_suite$Label.json"
if (!$info.complete) { exit 1 }
exit 0
