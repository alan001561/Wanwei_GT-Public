[CmdletBinding()]
param([switch]$CheckOnly)

# 仅限 31 组。串行启动本地无窗口主场景和安全检查，不触发导入、长路、实绘或重建。
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
if ((Split-Path -Leaf $root) -ne '31_jadefalls') { throw '只能在 31_jadefalls 独立目录执行' }
$proof = Join-Path $root 'proof/headless'
$manifest = Join-Path $proof '31_safety.json'
$utf8 = [Text.UTF8Encoding]::new($false,$true)
$original = [ordered]@{
    'proof/headless/31_traverse.json' = 'faff77d32dc89217a8aeda0852d66b1755dbba129abd13633b3d16be0d7624a8'
    'proof/headless/31_traverse.log' = 'bc812fd075090866a8d2e7cd885901c30210035b347273b4554e59f8c4709d40'
    'project/tests/31_traverse.gd' = 'acf831c23ba6e94c5e777202b6bf397bffdafd4a5977cdad1e21a80c3665f243'
    'project/districts/glass_deep/31_jadefalls/art/31_district.res' = 'cd51fc0b1d95d5ac77809a9d1dc3decbbc4dc542a9403c7cd8f7bdda08184fde'
}
if (Test-Path -LiteralPath (Join-Path $root '_local/31_godot.log')) {
    $original['_local/31_godot.log']=$original['proof/headless/31_traverse.log']
}

function Read-JadeText([string]$Path) {
    return [IO.File]::ReadAllText($Path,$utf8)
}
function Get-JadeDigest([string]$RelativePath) {
    return (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $root $RelativePath)).Hash.ToLowerInvariant()
}
function Test-JadeOriginal {
    foreach ($name in $original.Keys) {
        if ((Get-JadeDigest $name) -ne $original[$name]) { throw "历史证据或地貌不符，停止复测 $name" }
    }
}
function Get-JadeSources {
    $result=[ordered]@{}
    foreach ($path in @('project/project.godot','sources/tools/31_safety.ps1')) {
        $result[$path]=Get-JadeDigest $path
    }
    foreach ($dir in @('project/demo','project/tests','project/districts/glass_deep/31_jadefalls')) {
        foreach ($file in (Get-ChildItem -LiteralPath (Join-Path $root $dir) -Recurse -File | Sort-Object FullName)) {
            if ($file.Extension -notin @('.gd','.tscn','.gdshader','.gdshaderinc')) { continue }
            $path=$file.FullName.Substring($root.Length+1).Replace('\','/')
            $result[$path]=Get-JadeDigest $path
        }
    }
    return $result
}
function Test-JadeLog([string]$Text,[string]$Step) {
    if ($Text -match '(?im)\b(ERROR|WARNING|FATAL|CRASH)\b|未通过\s*\|') {
        throw "日志出现异常 $Step`n$Text"
    }
}
function Test-JadeReports([string]$Folder,[string]$Id) {
    $smoke=Read-JadeText (Join-Path $Folder '31_smoke.log')
    $verify=Read-JadeText (Join-Path $Folder '31_verify.log')
    Test-JadeLog $smoke '主场景'
    Test-JadeLog $verify '安全检查'
    foreach ($label in @('smoke','verify')) {
        $console=Read-JadeText (Join-Path $Folder "31_$label.console.txt")
        Test-JadeLog $console "完整控制台 $label"
        if ($console -notmatch '31 退出 \| 播放器已停止 \| 返回码 0') { throw "缺少控制台退出标志 $label" }
    }
    if ($smoke -notmatch '31 退出 \| 播放器已停止 \| 返回码 0' -or $verify -notmatch '31 退出 \| 播放器已停止 \| 返回码 0') {
        throw '退出阶段未执行完毕'
    }
    $data=(Read-JadeText (Join-Path $Folder '31_verify.json')) | ConvertFrom-Json
    if ($smoke -notmatch '31 主场景已装配.+交互 38 \| 音源 12' -or
        $smoke -notmatch '31 无窗口烟测 \| 物理步 43 .+恢复 0 \| 通过 true') { throw '未读到完整的主场景成功记录' }
    if ($data.driver -ne 'headless' -or $data.main -ne 'res://demo/31_demo.tscn' -or $data.run_id -ne $Id -or
        $data.exit -ne 0 -or $data.failed -ne 0 -or $data.stages -ne 15 -or $data.count -ne $data.tests.Length -or
        $verify -notlike "*31 独立复测 | $($data.count) 项 | 失败 0 | 键事件 $($data.key_events) | 返回码 0*") {
        throw '安全报告、运行编号或成功标志不一致'
    }
    $groups=@{'入口'=9;'冻结接口'=14;'故障注入'=3;'索道'=8;'攀缘'=18;'吊篮'=5;'落水'=20;
        '输入镜头'=3;'隔离档'=8;'实物短线'=2;'原证据'=2;'制动输入'=8;'动作净空'=9;'斜向起步'=6;'主场景素材'=2}
    foreach ($row in $data.tests) {
        if ($row.pass -isnot [bool] -or -not $row.pass -or -not $groups.ContainsKey($row.group)) { throw "未通过 $($row.case)" }
        $groups[$row.group]--
    }
    if (@($groups.Values | Where-Object { $_ -ne 0 }).Count) { throw '验收分组项目数与预期不符' }
    $trip=$data.observations.short_trip
    $order='lift/0,climb/0,climb/0,climb/1,climb/1,climb/2,climb/2,hut/curd,zip,lift/1,hut/share,return'
    if (-not $trip.ok -or $trip.recoveries -ne 0 -or $trip.walking_m -lt 700 -or ($trip.operations.key -join ',') -ne $order -or
        $trip.inventory.'31_jadefalls/留碗' -ne 1 -or $trip.inventory.'31_jadefalls/豆花' -ne 1 -or
        $data.observations.prior_read_only.legs -ne 41 -or $data.observations.prior_read_only.steps -ne 117926) { throw '短线或保留证据不完整' }
    return $data
}
function Invoke-JadeHeadless([string]$Label,[string]$Tail) {
    $log=Join-Path $stage "31_$Label.log"
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$godot
    $start.WorkingDirectory=$root
    $start.UseShellExecute=$false
    $start.CreateNoWindow=$true
    $start.RedirectStandardOutput=$true
    $start.RedirectStandardError=$true
    $start.StandardOutputEncoding=$utf8
    $start.StandardErrorEncoding=$utf8
    $start.Arguments="--headless --path project --log-file `"$log`" --quit-after 360 $Tail"
    foreach ($envName in @('TEMP','TMP','APPDATA','LOCALAPPDATA')) { $start.EnvironmentVariables[$envName]=$stage }
    $child=[Diagnostics.Process]::Start($start)
    try {
        $out=$child.StandardOutput.ReadToEndAsync()
        $err=$child.StandardError.ReadToEndAsync()
        $child.WaitForExit()
        $transcript=$out.Result+"`n"+$err.Result
        [IO.File]::WriteAllText((Join-Path $stage "31_$Label.console.txt"),$transcript,$utf8)
        if ($child.ExitCode -ne 0) { throw "无窗口步骤 $Label 退出码 $($child.ExitCode)`n$transcript" }
        Test-JadeLog $transcript $Label
        return $child.ExitCode
    } finally { $child.Dispose() }
}

Test-JadeOriginal
$source=Get-JadeSources
$outputs=@('31_smoke.log','31_verify.log','31_verify.json','31_smoke.console.txt','31_verify.console.txt')
if ($CheckOnly) {
    $stored=(Read-JadeText $manifest) | ConvertFrom-Json
    if ($stored.smoke_exit -ne 0 -or $stored.verify_exit -ne 0 -or $stored.failed -ne 0 -or
        $stored.owner -ne '31_jadefalls' -or @($stored.sources.PSObject.Properties).Count -ne $source.Count) { throw '验收清单与当前目录不一致' }
    foreach ($path in $source.Keys) {
        if ($stored.sources.$path -ne $source[$path]) { throw "复测后源文件发生变化 $path" }
    }
    foreach ($name in $outputs) {
        if ($stored.outputs.$name -ne (Get-JadeDigest "proof/headless/$name")) { throw "报告摘要异常 $name" }
    }
    $verified=Test-JadeReports $proof $stored.run_id
    if ($verified.count -ne $stored.assertions) { throw '验收项目数不一致' }
    Write-Output "只读核验通过，既有报告 $($verified.count) 项，原 41 段与地貌摘要一致。未运行引擎。"
    return
}
$parent=(Get-Item -LiteralPath $root)
while ($null -ne $parent) {
    $godot=Join-Path $parent.FullName '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'
    if (Test-Path -LiteralPath $godot -PathType Leaf) { break }
    $parent=$parent.Parent
}
if ($null -eq $parent) { throw '未找到项目指定的 Godot 4.8 控制台程序' }
if ((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory -lt 1MB) { throw '空闲内存不足 1 GiB，此时可用 -CheckOnly 只读核验' }
$id=[guid]::NewGuid().ToString('N')
$stage=Join-Path $root "_local/31_check_$id"
$null=New-Item -ItemType Directory -Path $stage
Write-Output "本次隔离目录 _local/31_check_$id"
$started=[DateTime]::UtcNow.ToString('o')
$smokeExit=Invoke-JadeHeadless 'smoke' '-- --guest --smoke'
$verifyExit=Invoke-JadeHeadless 'verify' "--script res://tests/verify.gd -- --safety-run=$id"
$verified=Test-JadeReports $stage $id
Test-JadeOriginal
if (($source | ConvertTo-Json -Compress) -ne ((Get-JadeSources) | ConvertTo-Json -Compress)) { throw '复测期间源文件变更，本次结果仅保留在隔离目录' }
$hashes=[ordered]@{}
foreach ($name in $outputs) {
    Copy-Item -LiteralPath (Join-Path $stage $name) -Destination (Join-Path $proof $name)
    $hashes[$name]=Get-JadeDigest "proof/headless/$name"
}
$evidence=[ordered]@{
    owner='31_jadefalls';run_id=$id;started_utc=$started;finished_utc=[DateTime]::UtcNow.ToString('o')
    engine=(Read-JadeText (Join-Path $stage '31_smoke.log')).Split("`n")[0].Trim()
    smoke_exit=$smokeExit;verify_exit=$verifyExit;assertions=$verified.count;failed=$verified.failed
    original_before_and_after=$original;sources=$source;outputs=$hashes
}
[IO.File]::WriteAllText($manifest,($evidence | ConvertTo-Json -Depth 6)+"`n",$utf8)
Write-Output "主场景及安全检查通过，共 $($verified.count) 项。短线步行 $($verified.observations.short_trip.walking_m) 米，零恢复。原 41 段已核对摘要。"
