param(
    [string]$GodotPath=$env:HW43_GODOT,
    [switch]$KeepProof,
    [ValidateSet('R5.1')][string]$Receipt
)
# 单进程顺序复测。没有导入、烘焙、图形取景、联网或写入演示存档的分支。
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$utf=[Text.UTF8Encoding]::new($false)
$job=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$owner=$job
$fromVersion=(Split-Path -Leaf (Split-Path -Parent $job)) -eq 'handoff'
if ($fromVersion) { $owner=Split-Path -Parent (Split-Path -Parent $job) }
if ((Split-Path -Leaf $owner) -ne '43_hearthwheel') { throw '请从 43_hearthwheel 本组复测。' }
if ($KeepProof -and ($Receipt -or $fromVersion)) { throw '固定版本只读，复测请省略 KeepProof。' }
if ($Receipt) { $job=Join-Path $owner "handoff/$Receipt" }
if (!$GodotPath) { $GodotPath=Join-Path $owner '../../../../../.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe' }
$engine=(Resolve-Path -LiteralPath $GodotPath).Path
$project=Join-Path $job 'project'
$scratch=Join-Path $owner 'work'
$run=if ($Receipt) {'43_receipt'} else {'43_final'}
$out=Join-Path $scratch $run
$proof=Join-Path $owner 'proof/43_final'
$engineLog=Join-Path $scratch '43_final_engine.log'
if ($KeepProof -and (Test-Path -LiteralPath $proof)) { throw '已保留本批正式证明，不覆盖。只复跑请省略 KeepProof。' }
foreach ($dir in @($job,$project,$scratch,$out,(Join-Path $owner 'proof'))) {
    if ((Test-Path -LiteralPath $dir) -and ((Get-Item -LiteralPath $dir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw '复测目录存在重定向，保留断点。'
    }
}
if (!(Test-Path -LiteralPath (Join-Path $project 'project.godot'))) { throw '项目入口缺失。' }
New-Item -ItemType Directory -Path $scratch,$out -Force | Out-Null
$start=[DateTime]::UtcNow
$results=[Collections.Generic.List[object]]::new()
$saved=@{}
$batch=[Guid]::NewGuid().ToString('N')
function Invoke-HearthwheelFinalTest {
    param([string]$Tag,[string[]]$Args43,[string]$End,[switch]$Node43)
    $begin=[DateTime]::UtcNow
    if ($Node43) {
        $raw=@(& node @Args43 2>&1 | ForEach-Object { $_.ToString() })
        $code=$LASTEXITCODE
        $record=''
        $cmd='node '+($Args43 -join ' ')
    } else {
        $head=@('--headless','--audio-driver','Dummy','--single-threaded-scene','--path',$project,'--log-file',$engineLog)
        $raw=@(& $engine @head @Args43 2>&1 | ForEach-Object { $_.ToString() })
        $code=$LASTEXITCODE
        $record=Get-Content -Raw -Encoding UTF8 -LiteralPath $engineLog
        $cmd='godot --headless --audio-driver Dummy --single-threaded-scene --path project --log-file work/43_final_engine.log '+($Args43 -join ' ')
    }
    $text=($raw -join "`n")+"`n"
    $scan=$text+"`n"+$record
    if ($code -ne 0 -or $scan -match '(?im)^\s*(?:(?:USER |SCRIPT |SHADER |FATAL )?ERROR|WARNING|ERR_|不通过|输入验收失败|43 \S*失败)\b' -or $text -notmatch $End) {
        Write-Output $text
        throw "本次串行检查 $Tag 未完成，退出码 $code。请查本组 work 目录。"
    }
    if ($text -match '(?i)(\b[a-z]:[\\/](?!/)|/(?:Users|home)/|\.worktrees[\\/])') { throw '日志带本机路径，未收录。' }
    $file="43_$Tag.log"
    $log=Join-Path $out $file
    [IO.File]::WriteAllText($log,$text,$utf)
    $match=[regex]::Match($text,'(?:断言|逻辑合计)\s+(\d+)\s+失败\s+0\b')
    $n=if ($match.Success) {[int]$match.Groups[1].Value} else {0}
    $ms=[int]([DateTime]::UtcNow-$begin).TotalMilliseconds
    $results.Add([ordered]@{id=$Tag;command=$cmd;log=$file;exit=$code;assertions=$n;elapsed_ms=$ms;sha256=(Get-FileHash -LiteralPath $log -Algorithm SHA256).Hash.ToLowerInvariant();marker=$raw[-1]})
    Write-Output "43 $Tag  $($raw[-1])"
}
Push-Location -LiteralPath $job
try {
    foreach ($name in @('APPDATA','LOCALAPPDATA','TMP','TEMP','HOME','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME')) {
        $saved[$name]=[Environment]::GetEnvironmentVariable($name,'Process')
        [Environment]::SetEnvironmentVariable($name,$scratch,'Process')
    }
    $version=(& $engine --headless --version | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.\d+') { throw '无法读取 Godot 版本。' }
    $nodeVersion=(& node --version | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) { throw '缺少本组网格审查工具。' }
    Write-Output "43 本机无窗口串行复测  Godot $version  Node $nodeVersion"
    Invoke-HearthwheelFinalTest 'module' @('--quit-after','5','--scene','res://districts/glass_deep/43_hearthwheel/module.tscn') '43 模块就绪 .*作坊 8 .*外口 3'
    Invoke-HearthwheelFinalTest 'guest' @('--quit-after','30','--','--guest','--no-save43') '43 独立场景就绪 .*相机 true .*玩家档 隔离'
    Invoke-HearthwheelFinalTest 'verify' @('--script','res://tests/verify.gd','--quit-after','240') '43 验收完成 .*失败 0\b'
    if (!$Receipt) {
        Invoke-HearthwheelFinalTest 'ledger' @('--script','res://tests/43_logic.gd','--quit-after','180') '43 逻辑合计 .*失败 0\b'
        Invoke-HearthwheelFinalTest 'inputs' @('--fixed-fps','60','--quit-after','9800','--script','res://tests/43_inputs.gd','--',"--test43=$batch") '43 入口实走完成 .*失败 0\b'
        Invoke-HearthwheelFinalTest 'reopen' @('--fixed-fps','60','--quit-after','60','--script','res://tests/43_inputs.gd','--',"--test43=$batch",'--reopen43') '43 独立进程重开 .*失败 0\b'
        Invoke-HearthwheelFinalTest 'manual' @('--fixed-fps','60','--quit-after','9800','--script','res://tests/43_inputs.gd','--','--manual43') '43 入口实走完成 .*失败 0\b'
        foreach ($test in @(
            @('contacts','240','装配结束'),@('faults','240','故障完成'),@('cutoff','10500','中断实操结束'),
            @('controls','900','操控完成'),@('guide_walk','26000','跟随引导完成'),@('journey','38000','环行结束')
        )) {
            Invoke-HearthwheelFinalTest $test[0] @('--fixed-fps','60','--script',"res://tests/43_$($test[0]).gd",'--quit-after',$test[1]) ("43 "+$test[2]+' .*失败 0\b')
        }
        Invoke-HearthwheelFinalTest 'sound' @('--quit-after','1800','--script','res://tests/43_sound.gd','--','--mix43') '43 声测完成 .*失败 0\b'
        Invoke-HearthwheelFinalTest 'capture' @('--fixed-fps','60','--quit-after','180','--script','res://tests/43_capture.gd','--','--no-save43','--plan43') '43 无窗口机位检查 .*出图 0 .*失败 0\b'
        Invoke-HearthwheelFinalTest 'mesh' @('sources/43_mesh_audit.mjs') '43 网格完成 .*失败 0\b' -Node43
        $trace=Join-Path $scratch '43_transects.csv'
        $traceStart=[DateTime]::UtcNow
        Invoke-HearthwheelFinalTest 'walk' @('--fixed-fps','60','--script','res://tests/43_walk.gd','--quit-after','149000','--','--trace43') '43 长路结束 .*失败 0\b'
        if ((Get-Item -LiteralPath $trace).LastWriteTimeUtc -lt $traceStart) { throw '落脚记录未刷新。' }
        Invoke-HearthwheelFinalTest 'trace' @('sources/43_trace.mjs','--work') '43 独立复算完成 .*失败 0\b' -Node43
        Copy-Item -LiteralPath $trace -Destination (Join-Path $out '43_transects.csv')
    }
    $sum=[int](($results | ForEach-Object { $_.assertions }) | Measure-Object -Sum).Sum
    $record=[ordered]@{owner='43_hearthwheel';mode=$run;engine=$version;node=$nodeVersion;utc_begin=$start.ToString('o');utc_end=[DateTime]::UtcNow.ToString('o');assertions=$sum;runs=$results}
    [IO.File]::WriteAllText((Join-Path $out '43_runs.json'),($record | ConvertTo-Json -Depth 7)+"`n",$utf)
    if ($KeepProof) {
        New-Item -ItemType Directory -Path $proof | Out-Null
        foreach ($file in @($results | ForEach-Object { $_.log })+@('43_transects.csv','43_runs.json')) {
            Copy-Item -LiteralPath (Join-Path $out $file) -Destination (Join-Path $proof $file)
        }
    }
    Write-Output "43 串行复测完成  $($results.Count) 项进程记录  $sum 项断言  失败 0"
} finally {
    foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name,$saved[$name],'Process') }
    Pop-Location
}
