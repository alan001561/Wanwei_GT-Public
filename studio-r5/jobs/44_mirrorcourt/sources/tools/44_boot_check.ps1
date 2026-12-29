# 只运行本组无窗口启动和行走测试。直接执行本脚本时不会启动编辑器或进行导入。
[CmdletBinding()]
param(
    [switch]$FullRoute,
    [switch]$RealTime,
    [switch]$FaultCheckOnly
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '44_env.ps1')
if (-not (Test-Path -LiteralPath $Godot44 -PathType Leaf)) { throw '请在本进程设置 MC44_GODOT 指向本地控制台程序' }

function Confirm-MirrorCourtEvidence {
    param([string]$Log,[int]$Code,[string]$Marker)
    if ($Code -ne 0) {throw "引擎退出值 $Code"}
    $bad = [regex]::Match($Log,'(?im)^\s*(?:SCRIPT ERROR|SHADER ERROR|ERROR|WARNING|FATAL|44 失败|44 跨页失败|44 连通支路失败)\b[^\r\n]*')
    if ($bad.Success) {throw ('引擎异常 '+$bad.Value.Trim())}
    if (-not $Log.Contains($Marker)) {throw "未收到完成标记 $Marker"}
}

function Invoke-MirrorCourtProbe {
    param([string]$Id,[string]$Marker,[string[]]$LaunchOptions)
    $result = & $Godot44 --headless --path project @LaunchOptions 2>&1
    $code = $LASTEXITCODE
    $clean = (@($result | ForEach-Object {([string]$_).Replace($Area44,'<本组>')}) -join "`n")+"`n"
    [System.IO.File]::WriteAllText((Join-Path $Evidence44 "44_recheck_$Id.log"),$clean,[Text.UTF8Encoding]::new($false))
    Write-Output $clean.Trim()
    Confirm-MirrorCourtEvidence -Log $clean -Code $code -Marker $Marker
}

# 实际失败日志回放。即使引擎返回 0，仍要拒收有脚本错误的输出。
$baseline = Join-Path $Area44 'proof\44_before.log'
if (Test-Path -LiteralPath $baseline -PathType Leaf) {
    $rejected = $false
    try {
        Confirm-MirrorCourtEvidence -Log ([IO.File]::ReadAllText($baseline)) -Code 0 -Marker 'Godot Engine'
    } catch {
        if ($_.Exception.Message.StartsWith('引擎异常')) { $rejected = $true } else { throw }
    }
    if (-not $rejected) {throw '未拦截历史缺依赖日志'}
    Write-Output '已拦截退出值为 0 的历史缺依赖输出'
} elseif ($FaultCheckOnly) {
    throw '缺少真实故障样本'
}
if ($FaultCheckOnly) {return}

$module = 'districts/glass_deep/44_mirrorcourt'
$sources = @('project.godot',"$module/module.tscn",'demo/44_guest.tscn',"$module/44_court.gd",'demo/44_guest.gd',
    "$module/44_surface.gd","$module/44_stream.gd","$module/44_library.gd","$module/44_craft.gdshader","$module/44_water.gdshader",
    "$module/library/44_plan.json","$module/library/44_catalog.json","$module/library/44_fields.m44","$module/library/44_forms.m44",
    "$module/library/44_ground.m44","$module/library/44_inlay.m44","$module/library/44_inlay.json","$module/44_sound.gd",
    "$module/library/44_tide.json","$module/library/44_tide.m44","$module/44_weather.gd","$module/44_mist.gdshader",
    'demo/44_map.gd','demo/44_route.gd','demo/44_dish.gd','tests/verify.gd','tests/44_traverse.gd')
foreach ($file in $sources) {
    $location = Join-Path $Area44 "project\$file"
    if (-not (Test-Path -LiteralPath $location -PathType Leaf) -or (Get-Item -LiteralPath $location).Length -eq 0) {
        throw "独立入口缺少 $file"
    }
}
Write-Output ("独立入口必需文件 {0} 项齐备" -f $sources.Count)
Invoke-MirrorCourtProbe -Id 'standalone' -Marker '44_独立试玩已就绪' -LaunchOptions @('--quit-after','12','--','--guest')
$options = @('--script','res://tests/verify.gd')
if (-not $RealTime) {$options = @('--fixed-fps','60') + $options}
Invoke-MirrorCourtProbe -Id 'entry_verify' -Marker '44_VERIFY_PASS' -LaunchOptions $options
if ($FullRoute) {
    Invoke-MirrorCourtProbe -Id 'entry_traverse' -Marker '44_TRAVERSE_PASS' -LaunchOptions @('--fixed-fps','60','--script','res://tests/44_traverse.gd')
}
Write-Output '44 独立启动检查完成'
