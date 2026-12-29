param(
    [ValidateSet('build','verify','import','play','smoke','audit','bench','blend','pack','readback','run','version','shots','check')]
    [string]$Step = 'verify',
    [string]$Tools = $env:HONEYREEF_TOOLS,
    [string]$Version = 'R5.1.0',
    [string]$Test = 'verify',
    [switch]$Scheduled,
    [switch]$Diagnostics,
    [switch]$Realtime,
    [ValidateSet('','write','read')][string]$Phase = '',
    [string]$Series = ''
)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$job = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if (-not $Tools) {
    $cursor = [IO.DirectoryInfo]$job
    while ($cursor -and -not (Test-Path -LiteralPath (Join-Path $cursor.FullName '.tools\godot-4.8'))) { $cursor = $cursor.Parent }
    if ($cursor) { $Tools = Join-Path $cursor.FullName '.tools' }
}
if (-not $Tools) { throw '请通过 -Tools 指定已有的专用工具目录。' }
$godot = Join-Path $Tools 'godot-4.8\Godot_v4.8-stable_win64_console.exe'
$blender = Join-Path $Tools 'blender-4.5.16\blender-4.5.16-windows-x64'
$python = Join-Path $blender '4.5\python\bin\python.exe'
$work = Join-Path $job '.scratch'
foreach ($dir in @('home','roaming','local','tmp','logs','config','data','scripts')) {
    [void][IO.Directory]::CreateDirectory((Join-Path $work $dir))
}
if ($Test -notmatch '^[a-z0-9_]+$') { throw '无效的测试名' }
if ($Series -and $Series -notmatch '^t[0-9_]{1,38}$') { throw '分册编号不合法' }
if ($Version -notmatch '^R5\.[0-9]+\.[0-9]+$') { throw '版本必须是 R5.次版.修订' }
if ($Step -in @('play','bench','shots','import') -and -not $Scheduled) { throw '这些操作留给已排期的主控，请在排期内带 -Scheduled。' }
$oldVars=@{}
foreach ($key in @('APPDATA','LOCALAPPDATA','TMP','TEMP','HOME','USERPROFILE','BLENDER_USER_CONFIG','BLENDER_USER_DATAFILES','BLENDER_USER_SCRIPTS','PYTHONDONTWRITEBYTECODE','PYTHONUTF8')) {
    $oldVars[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
}
Push-Location -LiteralPath $job
try {
    $env:APPDATA = Join-Path $work 'roaming'
    $env:LOCALAPPDATA = Join-Path $work 'local'
    $env:HOME = Join-Path $work 'home'
    $env:USERPROFILE = $env:HOME
    $env:TMP = Join-Path $work 'tmp'
    $env:TEMP = $env:TMP
    $env:BLENDER_USER_CONFIG = Join-Path $work 'config'
    $env:BLENDER_USER_DATAFILES = Join-Path $work 'data'
    $env:BLENDER_USER_SCRIPTS = Join-Path $work 'scripts'
    $env:PYTHONDONTWRITEBYTECODE='1'
    $env:PYTHONUTF8='1'
    $log = Join-Path $work "logs\$Step-$Test.log"
    if ($Phase) { $log = Join-Path $work "logs\$Step-$Test-$Phase.log" }
    $common = @('--path','project','--log-file',$log)
    if ($Diagnostics) { $common += '--verbose' }
    if (-not $Realtime -and ($Step -eq 'verify' -or ($Step -eq 'run' -and $Test -eq '30_restart'))) { $common += @('--fixed-fps','60','--quit-after','6000') }
    if ($Step -eq 'run' -and $Test -eq '30_inventory') { $common += @('--fixed-fps','60','--quit-after','120') }
    if ($Step -eq 'run' -and $Test -eq '30_live') {
        if ($Realtime) { $common += @('--max-fps','60') } else { $common += @('--fixed-fps','60') }
        $common += @('--quit-after','2400')
    }
    $runFlags = @()
    if ($Phase -and $Series) { $runFlags = @('--', "--phase=$Phase", "--series=$Series") }
    switch ($Step) {
        'version' { & $godot --version; & "$blender\blender.exe" --background --factory-startup --version | Select-Object -First 1; & $python -B -c 'import sys,numpy; print(sys.version,numpy.__version__)' }
        'build' { & $python -B sources/art/30_make.py }
        'verify' { & $godot --headless @common --script res://tests/verify.gd }
        'check' { & $godot --headless @common --check-only --script "res://tests/$Test.gd" }
        'run' { & $godot --headless @common --script "res://tests/$Test.gd" @runFlags }
        'smoke' { & $godot --headless @common --fixed-fps 60 --quit-after 150 -- --guest }
        'audit' { & $python -B sources/tools/30_audit.py }
        'import' { & $godot --headless @common --import }
        'blend' { & "$blender\blender.exe" --background --factory-startup --threads 1 --python-exit-code 1 --python sources/art/30_editable.py }
        'pack' { & $python -B sources/tools/30_pack.py $Version }
        'readback' { & $python -B sources/tools/30_pack.py $Version --verify }
        'play' { & $godot @common --rendering-driver opengl3 -- --guest }
        'bench' { & $godot @common --rendering-driver opengl3 --script res://tests/30_scheduled.gd -- --bench }
        'shots' { & $godot @common --rendering-driver opengl3 --script res://tests/30_scheduled.gd -- --shots }
    }
    if ($LASTEXITCODE -ne 0) { throw "$Step 退出码 $LASTEXITCODE" }
    if ($Step -in @('smoke','run','verify','check')) {
        $text = [IO.File]::ReadAllText($log)
        if ($text -match '(?m)^(?:SCRIPT ERROR|ERROR|WARNING):') { throw '引擎日志含警告或异常，请查看本组隔离日志。' }
        if ($Step -eq 'smoke' -and $text -notmatch '30_主场景就绪 .*音频 22 .*挂点 38') { throw '未检测到完整的主场景启动记录。' }
        if ($Step -eq 'run' -and $Test -eq '30_inventory' -and $text -notmatch '花期库存  检查 \d+  失败 0') { throw '库存测试没有完整结束。' }
        if ($Step -eq 'run' -and $Test -eq '30_restart' -and $text -notmatch '本进程实走 .*失败 0') { throw '重启验证没有完整结束。' }
        if ($Step -eq 'run' -and $Test -eq '30_live' -and $text -notmatch '30_连贯操控结束 .*失败 0') { throw '主场景按键流程没有完整结束。' }
        if ($Step -eq 'verify' -and $text -notmatch '30_验收结束 .*失败 0') { throw '验收没有完整结束。' }
    }
} finally {
    Pop-Location
    foreach ($key in $oldVars.Keys) { [Environment]::SetEnvironmentVariable($key,$oldVars[$key],'Process') }
}
