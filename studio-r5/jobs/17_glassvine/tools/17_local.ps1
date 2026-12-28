# 从本组根运行。所有路径重定向只在本次子进程有效。
param(
    [ValidateSet('version','prepare','asset','waymarks','compile_signs','import','verify','demo_test','smoke','guide','lower','loft','detour','resume','inputs','views','guard','suite','capture','guest','package','readback','lean','patterns','performance','qa')]
    [string]$Mode='verify',
    [string]$Godot='', [string]$Blender='', [string]$Python='',
    [string]$Version='R5.17.1', [string]$Actor='', [switch]$Scheduled, [switch]$Collect
)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$false
[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new($false)
$job=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if ((Split-Path -Path $job -Leaf) -ne '17_glassvine') {throw '请从独立制作根的 tools/17_local.ps1 启动。'}
Set-Location -LiteralPath $job
$repo=[IO.Path]::GetFullPath((Join-Path $job '../../../../..'))
$bin=Join-Path $repo '.tools/blender-4.5.16/blender-4.5.16-windows-x64'
if (!$Godot) {$Godot=Join-Path $repo '.tools/godot-4.8/Godot_v4.8-stable_win64_console.exe'}
if (!$Blender) {$Blender=Join-Path $bin 'blender.exe'}
if (!$Python) {$Python=Join-Path $bin '4.5/python/bin/python.exe'}
foreach($d in @('proof','sandbox/home','sandbox/local','sandbox/temp','sandbox/tests','sandbox/captures','sandbox/blender','sandbox/blender/config','sandbox/blender/scripts','sandbox/blender/data','sandbox/blender/extensions')) {
    [void](New-Item -ItemType Directory -Path (Join-Path $job $d) -Force)
}
$env:APPDATA=Join-Path $job 'sandbox/home'
$env:LOCALAPPDATA=Join-Path $job 'sandbox/local'
$env:TEMP=Join-Path $job 'sandbox/temp'
$env:TMP=$env:TEMP
$env:BLENDER_USER_CONFIG=Join-Path $job 'sandbox/blender/config'
$env:BLENDER_USER_DATAFILES=Join-Path $job 'sandbox/blender/data'
$env:BLENDER_USER_SCRIPTS=Join-Path $job 'sandbox/blender/scripts'
$env:BLENDER_USER_EXTENSIONS=Join-Path $job 'sandbox/blender/extensions'
$env:PYTHONDONTWRITEBYTECODE='1'
$env:PYTHONUTF8='1'
$env:OPENBLAS_NUM_THREADS='1'
$env:OMP_NUM_THREADS='1'
$common=@('--headless','--path','project','--max-fps','90')
$extra=@()
if ($Actor) {
    if ($Actor -cnotmatch '^res://demo/17_[\p{L}0-9_-]+\.tscn$' -or $Actor -eq 'res://demo/17_guest.tscn' -or !(Test-Path -LiteralPath ('project/'+$Actor.Substring(6)) -PathType Leaf)) {throw '只接受本组演示层已有且获授权的角色场景。'}
    $extra+=("--actor="+$Actor)
}
if ($Mode -in @('import','guest','capture','performance') -and !$Scheduled) {throw '重型导入、显示和真绘只留给主控排期。普通自测用 suite。'}
if ($Collect -and $Mode -ne 'suite') {throw '仅完整复测可归档。'}
if ($Version -cnotmatch '^R5\.17\.[1-9][0-9]{0,3}$') {throw '版本号应为 R5.17.正整数。'}
$runTag=[DateTime]::UtcNow.ToString('yyyyMMdd_HHmmss_fff')+'_'+$PID
$run=Join-Path $job ('sandbox/tests/17_run_'+$runTag)
[void](New-Item -ItemType Directory -Path $run)
$rows=[Collections.Generic.List[object]]::new()
$utf8=[Text.UTF8Encoding]::new($false)
function Write-RunRecord {
    $record=[ordered]@{mode=$Mode;version=$Version;utc=[DateTime]::UtcNow.ToString('o');commands=$rows.ToArray()}
    [IO.File]::WriteAllText((Join-Path $run '17_results.json'),($record | ConvertTo-Json -Depth 10)+[Environment]::NewLine,$utf8)
}
function Test-EngineOutput([string]$Text,[string]$Marker,[int]$Code,[int]$Expected=0) {
    return ($Code -eq $Expected -and $Text.Contains($Marker) -and $Text -notmatch '(?im)(?:SCRIPT ERROR|ERROR:|WARNING:|leaked|parse error|exception:|Traceback \(most recent call last\))')
}
function Invoke-LocalCheck {
    param([string]$Name,[string[]]$Arguments,[string]$Marker,[string]$Report='',[int]$Expected=0,[string]$Tool=$Godot,[string]$Label='godot')
    $log=Join-Path $run "17_$Name.log"
    $started=[DateTime]::UtcNow
    $timer=[Diagnostics.Stopwatch]::StartNew()
    $lines=[Collections.Generic.List[string]]::new()
    Write-Host ("`n—— "+$Name+" ——")
    & $Tool @Arguments 2>&1 | ForEach-Object {
        $line=$_.ToString()
        $lines.Add($line)
        Write-Host $line
    }
    $rc=$LASTEXITCODE
    $timer.Stop()
    [IO.File]::WriteAllLines($log,$lines,$utf8)
    $full=$lines -join "`n"
    $ok=Test-EngineOutput $full $Marker $rc $Expected
    if ($Report -and $ok) {
        $file=Get-Item -LiteralPath ('project/isolated_17/'+$Report)
        $result=Get-Content -Encoding utf8 -Raw -LiteralPath $file.FullName | ConvertFrom-Json
        $ok=($file.LastWriteTimeUtc -ge $started -and $result.assertions -gt 0 -and $result.PSObject.Properties.Name -contains 'failures' -and $result.failures.Count -eq 0)
        if ($Name -eq 'views') {$ok=($ok -and $result.mode -eq 'projection_only' -and $result.frames_written -eq 0 -and $result.checks.Count -eq 48)}
        if ($Name -eq 'qa') {$ok=($ok -and $result.lamp_bases -eq 6 -and $result.clearance_rays -gt 10000)}
        Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $run $Report)
    }
    $logged=@($Arguments | ForEach-Object {if ($_ -eq $Godot) {'godot'} else {$_}})
    $rows.Add([ordered]@{name=$Name;tool=$Label;arguments=$logged;code=$rc;expected=$Expected;marker=$Marker;elapsed_ms=$timer.ElapsedMilliseconds;log="17_$Name.log";report=$Report;passed=$ok})
    Write-RunRecord
    if (!$ok) {throw "$Name 未通过。返回码 $rc，预期标记 $Marker。保留原始输出 sandbox/tests/17_run_$runTag/17_$Name.log。"}
}
function Invoke-ResumeChecks {
    $journey=[guid]::NewGuid().ToString('N')
    $previous=$null
    $seen=@()
    foreach ($n in 1..4) {
        $report="17_resume_$n.json"
        Invoke-LocalCheck "resume_$n" ($common+@('--script','res://tests/17_resume.gd','--',"--17-journey=$journey","--part=$n")) "17_RESUME_OK_$n" $report
        $part=Get-Content -Raw -Encoding utf8 -LiteralPath (Join-Path $run $report) | ConvertFrom-Json
        if ($part.pid -in $seen -or $part.part -ne $n) {throw '需要独立进程逐段核验。'}
        $seen+=$part.pid
        if ($null -ne $previous) {
            $before=$part.begin|ConvertTo-Json -Compress -Depth 6
            $after=$previous.end|ConvertTo-Json -Compress -Depth 6
            if ($before -cne $after) {throw "第 $n 个进程接档时位置、窖龄、路引、成品或制酿状态不符。"}
        }
        $previous=$part
    }
    Write-Host '四个进程，三次存退的完整交接记录一致。'
}
function Invoke-GuardChecks {
    foreach($test in @('capture','performance')) {
        Invoke-LocalCheck "reject_$test" ($common+@('--quit-after','90','--',"--$test")) '17_RENDER_BLOCKED' '' 2
    }
    foreach ($file in @('17_guest_before.log','17_guest_after01.log')) {
        $path=Join-Path $job ('proof/17_fixes/'+$file)
        if (!(Test-Path -LiteralPath $path)) {$path=Join-Path $job ('sandbox/tests/'+$file)}
        $log=Get-Content -Raw -Encoding utf8 -LiteralPath $path
        if ((Test-EngineOutput $log '17_GUEST_READY' 0) -or (Test-EngineOutput $log 'Godot Engine' 0)) {throw "错误日志被误判通过 $file"}
    }
    Write-Host '旧版缺入口及退出泄漏日志均被拒绝。'
}
function Invoke-CheckMode([string]$Selected) {
    switch ($Selected) {
        'version' {
            Invoke-LocalCheck 'version' @('--headless','--version') 'stable'
            Invoke-LocalCheck 'blender' @('--background','--factory-startup','--disable-autoexec','--version') 'Blender ' -Tool $Blender -Label 'blender'
            Invoke-LocalCheck 'python' @('-B','-c','import sys,numpy; print("Python",sys.version.split()[0],"NumPy",numpy.__version__)') 'NumPy' -Tool $Python -Label 'python'
        }
        'prepare' {Invoke-LocalCheck 'prepare' @('-B','sources/17_build.py') '原创音频' -Tool $Python -Label 'python'}
        'waymarks' {Invoke-LocalCheck 'waymarks' @('-B','sources/17_waymarks.py') '首圈路引母件 honey_path' -Tool $Python -Label 'python'}
        'asset' {Invoke-LocalCheck 'asset' ($common+@('--script','res://tests/17_compile.gd')) '原生音频编译与回读'}
        'compile_signs' {Invoke-LocalCheck 'compile_signs' ($common+@('--script','res://tests/17_compile_signs.gd')) '17_WAYMARKS_OK'}
        'smoke' {Invoke-LocalCheck 'smoke' ($common+@('--quit-after','15','--','--17-probe')) '17_GUEST_READY 主场景就绪，独立探针'}
        'verify' {Invoke-LocalCheck 'verify' ($common+@('--script','res://tests/verify.gd')) '17_VERIFY_OK' '17_verify.json'}
        'patterns' {Invoke-LocalCheck 'patterns' ($common+@('--script','res://tests/17_patterns.gd')) '17_PATTERNS_OK'}
        'lean' {Invoke-LocalCheck 'lean' ($common+@('--script','res://tests/17_low.gd')) '17_LEAN_OK'}
        'demo_test' {Invoke-LocalCheck 'demo_test' ($common+@('--script','res://tests/17_demo_test.gd')) '17_LOOP_OK' '17_loop_report.json'}
        'inputs' {Invoke-LocalCheck 'inputs' ($common+@('--script','res://tests/17_inputs.gd')) '17_INPUTS_OK' '17_inputs.json'}
        'guide' {Invoke-LocalCheck 'guide' ($common+@('--script','res://tests/17_wayfinder_test.gd')) '17_GUIDED_OK' '17_guided_0.json'}
        'lower' {Invoke-LocalCheck 'lower' ($common+@('--script','res://tests/17_wayfinder_test.gd','--','--lower')) '17_GUIDED_OK' '17_guided_1.json'}
        'loft' {Invoke-LocalCheck 'loft' ($common+@('--script','res://tests/17_wayfinder_test.gd','--','--loft')) '17_GUIDED_OK' '17_guided_2.json'}
        'detour' {Invoke-LocalCheck 'detour' ($common+@('--script','res://tests/17_detour.gd')) '17_DETOUR_OK' '17_detour.json'}
        'resume' {Invoke-ResumeChecks}
        'qa' {Invoke-LocalCheck 'qa' ($common+@('--script','res://tests/17_qa.gd')) '17_SIGNS_OK' '17_sights_report.json'}
        'views' {Invoke-LocalCheck 'views' ($common+@('--quit-after','1200','--','--17-check-views')) '17_VIEWS_OK' '17_views.json'}
        'guard' {Invoke-GuardChecks}
        'import' {Invoke-LocalCheck 'import' ($common+@('--import')) 'Godot Engine'}
        'guest' {Invoke-LocalCheck 'guest' (@('--path','project','--rendering-driver','opengl3','--','--guest')+$extra) '17_GUEST_READY'}
        'capture' {Invoke-LocalCheck 'capture' (@('--path','project','--rendering-driver','opengl3','--audio-driver','Dummy','--','--capture')+$extra) '17_VIEWS_OK'}
        'performance' {Invoke-LocalCheck 'performance' (@('--path','project','--rendering-driver','opengl3','--audio-driver','Dummy','--','--performance')+$extra) '17_VIEWS_OK'}
        'package' {Invoke-LocalCheck 'package' @('-B','sources/17_release.py',$Version,'--godot',$Godot) '17_PACKAGE_OK' -Tool $Python -Label 'python'}
        'readback' {Invoke-LocalCheck 'readback' @('-B','sources/17_release.py',$Version,'--readback') '17_READBACK_OK' -Tool $Python -Label 'python'}
    }
}
if ($Mode -eq 'suite') {
    $archive=Join-Path $job ('proof/17_suite_'+$Version)
    if ($Collect -and (Test-Path -LiteralPath $archive)) {throw '保留已有复验记录，请改用新的版本号或不加 -Collect。'}
    foreach ($case in @('smoke','guard','inputs','demo_test','guide','lower','loft','detour','resume','qa','views','patterns','lean','verify')) {Invoke-CheckMode $case}
    if ($Collect) {
        [void](New-Item -ItemType Directory -Path $archive)
        Get-ChildItem -LiteralPath $run -File | ForEach-Object {Copy-Item -LiteralPath $_.FullName -Destination $archive}
    }
    Write-Host "17_SUITE_OK 进程记录 $($rows.Count) 份，全部通过。"
} else {
    Invoke-CheckMode $Mode
}
Write-Host "记录保存在 sandbox/tests/17_run_$runTag"
