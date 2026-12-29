param(
    [string]$GodotPath=$env:HW43_GODOT,
    [switch]$KeepProof
)
# 只跑本组的无窗口入口，不触发导入、渲染或并行构建。
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$job=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$owner=$job
if ((Split-Path -Leaf (Split-Path -Parent $job)) -eq 'handoff') {
    $owner=Split-Path -Parent (Split-Path -Parent $job)
}
if (!$GodotPath) {
    $GodotPath=Join-Path $owner '../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
}
$engine=(Resolve-Path -LiteralPath $GodotPath).Path
$project=Join-Path $job 'project'
$scratch=Join-Path $owner 'work'
$out=Join-Path $scratch '43_recheck'
if ($KeepProof) { $out=Join-Path $scratch ('43_recheck_'+[Guid]::NewGuid().ToString('N')) }
foreach ($dir in @($project,$scratch,$out)) {
    if ((Test-Path -LiteralPath $dir) -and ((Get-Item -LiteralPath $dir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw '本组测试目录被替换为链接，请核对当前接手范围。'
    }
}
New-Item -ItemType Directory -Path $scratch,$out -Force | Out-Null
$envMap=@{}
foreach ($name in @('APPDATA','LOCALAPPDATA','TMP','TEMP','HOME','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME')) {
    $envMap[$name]=[Environment]::GetEnvironmentVariable($name,'Process')
}
function Invoke-HearthwheelProbe {
    param([string]$Tag,[string[]]$Arguments,[string]$Expected)
    $log=Join-Path $scratch "43_probe_$Tag.log"
    $opts=@('--headless','--audio-driver','Dummy','--single-threaded-scene','--path',$project,'--log-file',$log)
    $output=@(& $engine @opts @Arguments 2>&1 | ForEach-Object { $_.ToString() })
    $code=$LASTEXITCODE
    $text=$output -join "`n"
    $record=(Get-Content -LiteralPath $log -Raw -Encoding UTF8)
    Write-Output $text
    if ($code -ne 0 -or ($text+"`n"+$record) -match '(?im)^\s*(?:SCRIPT ERROR|ERROR|WARNING|SHADER ERROR|USER ERROR|不通过|输入验收失败)\s*[: ：]' -or $text -notmatch $Expected) {
        throw "43 检查 $Tag 未完成，退出码 $code。请核对 work/43_probe_$Tag.log"
    }
    if ($text -match '(?i)([a-z]:\\|/(?:Users|home)/)') { throw '日志包含本机路径，不写证明。' }
    [IO.File]::WriteAllText((Join-Path $out "43_$Tag.log"),$text+"`n",[Text.UTF8Encoding]::new($false))
}
try {
    foreach ($name in $envMap.Keys) { [Environment]::SetEnvironmentVariable($name,$scratch,'Process') }
    Invoke-HearthwheelProbe -Tag 'module' -Arguments @('--quit-after','5','--scene','res://districts/glass_deep/43_hearthwheel/module.tscn') -Expected '43 模块就绪 .*作坊 8 .*外口 3'
    Invoke-HearthwheelProbe -Tag 'guest' -Arguments @('--quit-after','30','--','--guest','--no-save43') -Expected '43 独立场景就绪 .*相机 true .*玩家档 隔离'
    Invoke-HearthwheelProbe -Tag 'verify' -Arguments @('--script','res://tests/verify.gd','--quit-after','240') -Expected '43 验收完成 .*失败 0\b'
    $batch=[Guid]::NewGuid().ToString('N')
    Invoke-HearthwheelProbe -Tag 'inputs' -Arguments @('--fixed-fps','60','--quit-after','9800','--script','res://tests/43_inputs.gd','--',"--test43=$batch") -Expected '43 入口实走完成 .*失败 0\b'
    Invoke-HearthwheelProbe -Tag 'reopen' -Arguments @('--fixed-fps','60','--quit-after','60','--script','res://tests/43_inputs.gd','--',"--test43=$batch",'--reopen43') -Expected '43 独立进程重开 .*失败 0\b'
    Invoke-HearthwheelProbe -Tag 'manual' -Arguments @('--fixed-fps','60','--quit-after','9800','--script','res://tests/43_inputs.gd','--','--manual43') -Expected '43 入口实走完成 .*失败 0\b'
    Invoke-HearthwheelProbe -Tag 'ledger' -Arguments @('--script','res://tests/43_logic.gd','--quit-after','180') -Expected '43 逻辑合计 .*失败 0\b'
    Write-Output '43 双入口、实例、输入及原账本串行检查全部完成。'
} finally {
    foreach ($name in $envMap.Keys) { [Environment]::SetEnvironmentVariable($name,$envMap[$name],'Process') }
}
